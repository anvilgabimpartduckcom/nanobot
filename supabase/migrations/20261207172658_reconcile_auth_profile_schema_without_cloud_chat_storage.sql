-- Reconcile live nanobot auth/profile schema without restoring cloud chat persistence.
-- Regular and incognito chats remain browser-local; shared chats remain in Cloudflare D1.

GRANT USAGE ON SCHEMA public TO anon, authenticated, service_role;

-- Frontend profile fields. Existing production profile count was verified as zero,
-- so salt can be made NOT NULL without inventing salts or rewriting encrypted data.
ALTER TABLE public.user_profiles
  ADD COLUMN IF NOT EXISTS theme TEXT DEFAULT 'Neon Black';
ALTER TABLE public.user_profiles
  ADD COLUMN IF NOT EXISTS salt TEXT;
ALTER TABLE public.user_profiles
  ADD COLUMN IF NOT EXISTS auth_email TEXT;

ALTER TABLE public.user_profiles
  ALTER COLUMN salt SET NOT NULL;
ALTER TABLE public.user_profiles
  ALTER COLUMN theme SET DEFAULT 'Neon Black';
ALTER TABLE public.user_profiles
  ALTER COLUMN ai_instructions SET DEFAULT '';
ALTER TABLE public.user_profiles
  ALTER COLUMN model_training SET DEFAULT TRUE;

-- API keys are encrypted per account; duplicate ciphertext/key values must not
-- prevent separate users from registering.
ALTER TABLE public.user_profiles
  DROP CONSTRAINT IF EXISTS user_profiles_openrouter_key_key;
ALTER TABLE public.user_profiles
  DROP CONSTRAINT IF EXISTS user_profiles_tavily_key_key;
ALTER TABLE public.user_profiles
  DROP CONSTRAINT IF EXISTS user_profiles_username_key;

-- Case-insensitive username and internal auth-email uniqueness.
CREATE UNIQUE INDEX IF NOT EXISTS uq_user_profiles_lower_username
  ON public.user_profiles (pg_catalog.lower(username));
CREATE UNIQUE INDEX IF NOT EXISTS uq_user_profiles_lower_auth_email
  ON public.user_profiles (pg_catalog.lower(auth_email))
  WHERE auth_email IS NOT NULL;

-- Backfill only nanobot-generated internal addresses. Never copy personal email
-- addresses from auth.users into the application profile.
UPDATE public.user_profiles AS up
SET auth_email = pg_catalog.lower(pg_catalog.btrim(au.email))
FROM auth.users AS au
WHERE up.id = au.id
  AND (up.auth_email IS NULL OR pg_catalog.btrim(up.auth_email) = '')
  AND au.email IS NOT NULL
  AND (
    pg_catalog.lower(pg_catalog.btrim(au.email)) LIKE '%@nanobot.internal'
    OR pg_catalog.lower(pg_catalog.btrim(au.email)) LIKE '%@nanobot.auth.internal'
  );

-- Owner-scoped profile access; no anonymous direct table access.
ALTER TABLE public.user_profiles ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can select own profile" ON public.user_profiles;
DROP POLICY IF EXISTS "Users can view own profile" ON public.user_profiles;
DROP POLICY IF EXISTS "Users can view their own profile" ON public.user_profiles;
DROP POLICY IF EXISTS "Users can insert own profile" ON public.user_profiles;
DROP POLICY IF EXISTS "Users can insert their own profile" ON public.user_profiles;
DROP POLICY IF EXISTS "Users can update own profile" ON public.user_profiles;
DROP POLICY IF EXISTS "Users can update their own profile" ON public.user_profiles;
DROP POLICY IF EXISTS "Users can delete own profile" ON public.user_profiles;
DROP POLICY IF EXISTS "Users can delete their own profile" ON public.user_profiles;

CREATE POLICY "Users can view their own profile"
  ON public.user_profiles FOR SELECT TO authenticated
  USING ((SELECT auth.uid()) = id);
CREATE POLICY "Users can insert their own profile"
  ON public.user_profiles FOR INSERT TO authenticated
  WITH CHECK ((SELECT auth.uid()) = id);
CREATE POLICY "Users can update their own profile"
  ON public.user_profiles FOR UPDATE TO authenticated
  USING ((SELECT auth.uid()) = id)
  WITH CHECK ((SELECT auth.uid()) = id);
CREATE POLICY "Users can delete their own profile"
  ON public.user_profiles FOR DELETE TO authenticated
  USING ((SELECT auth.uid()) = id);

REVOKE ALL ON TABLE public.user_profiles FROM PUBLIC, anon;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.user_profiles TO authenticated;
GRANT ALL ON TABLE public.user_profiles TO service_role;

-- Retain the legacy chats table and its data, but disable new authenticated
-- writes. Owners may only read/delete their own legacy rows.
ALTER TABLE public.chats ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can manage own chats" ON public.chats;
DROP POLICY IF EXISTS "Users can view own chats" ON public.chats;
DROP POLICY IF EXISTS "Users can delete own chats" ON public.chats;

CREATE POLICY "Users can view own chats"
  ON public.chats FOR SELECT TO authenticated
  USING ((SELECT auth.uid()) = user_id);
CREATE POLICY "Users can delete own chats"
  ON public.chats FOR DELETE TO authenticated
  USING ((SELECT auth.uid()) = user_id);

REVOKE ALL ON TABLE public.chats FROM PUBLIC, anon, authenticated;
GRANT SELECT, DELETE ON TABLE public.chats TO authenticated;
GRANT ALL ON TABLE public.chats TO service_role;

-- Username availability RPC: invalid input fails closed.
CREATE OR REPLACE FUNCTION public.check_username_available(username_to_check TEXT)
RETURNS BOOLEAN
LANGUAGE sql
SECURITY DEFINER
SET search_path = ''
STABLE
AS $$
  SELECT CASE
    WHEN username_to_check IS NULL
      OR pg_catalog.length(pg_catalog.btrim(username_to_check)) < 2
      OR pg_catalog.length(pg_catalog.btrim(username_to_check)) > 32
      OR pg_catalog.btrim(username_to_check) !~ '^[a-zA-Z0-9_.-]+$'
    THEN FALSE
    ELSE NOT EXISTS (
      SELECT 1
      FROM public.user_profiles AS up
      WHERE pg_catalog.lower(up.username) = pg_catalog.lower(pg_catalog.btrim(username_to_check))
    )
  END;
$$;

REVOKE ALL ON FUNCTION public.check_username_available(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.check_username_available(TEXT) TO anon, authenticated;

-- Resolve usernames only to nanobot-generated internal Supabase Auth addresses.
-- This RPC never returns a personal email address or profile credentials.
CREATE OR REPLACE FUNCTION public.get_auth_email_for_username(username_to_lookup TEXT)
RETURNS TEXT
LANGUAGE sql
SECURITY DEFINER
SET search_path = ''
STABLE
AS $$
  SELECT resolved.candidate_email
  FROM (
    SELECT pg_catalog.lower(
      pg_catalog.btrim(
        CASE
          WHEN pg_catalog.lower(pg_catalog.btrim(au.email)) LIKE '%@nanobot.internal'
            OR pg_catalog.lower(pg_catalog.btrim(au.email)) LIKE '%@nanobot.auth.internal'
          THEN au.email
          ELSE up.auth_email
        END
      )
    ) AS candidate_email
    FROM public.user_profiles AS up
    JOIN auth.users AS au
      ON au.id = up.id
     AND au.deleted_at IS NULL
    WHERE username_to_lookup IS NOT NULL
      AND pg_catalog.length(pg_catalog.btrim(username_to_lookup)) BETWEEN 2 AND 32
      AND pg_catalog.btrim(username_to_lookup) ~ '^[a-zA-Z0-9_.-]+$'
      AND pg_catalog.lower(up.username) = pg_catalog.lower(pg_catalog.btrim(username_to_lookup))
    LIMIT 1
  ) AS resolved
  WHERE pg_catalog.strpos(resolved.candidate_email, '@') > 1
    AND (
      resolved.candidate_email LIKE '%@nanobot.internal'
      OR resolved.candidate_email LIKE '%@nanobot.auth.internal'
    );
$$;

REVOKE ALL ON FUNCTION public.get_auth_email_for_username(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.get_auth_email_for_username(TEXT) TO anon, authenticated;

-- Deliberately do not create Supabase conversations/messages/file outputs,
-- save_conversation_and_messages(), or delete_user_account().
-- Active account deletion is handled by Cloudflare Worker using Supabase Auth
-- Admin API and D1 cleanup. Legacy profile/chat rows remain available to that flow.

NOTIFY pgrst, 'reload schema';
