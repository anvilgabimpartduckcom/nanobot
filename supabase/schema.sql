-- nanobot canonical Supabase schema.
-- Chat retention policy:
--   * regular and incognito chats: browser localStorage only
--   * shared chats: Cloudflare Worker + D1 only
--   * Supabase: authentication and user profile/account settings only
--
-- Historical migrations may mention legacy cloud chat tables. Do not reintroduce
-- those tables or their persistence RPCs in new installations.

CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
GRANT USAGE ON SCHEMA public TO anon, authenticated, service_role;

CREATE TABLE IF NOT EXISTS public.user_profiles (
  id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  username TEXT NOT NULL,
  auth_email TEXT,
  openrouter_key TEXT NOT NULL,
  tavily_key TEXT NOT NULL,
  ai_instructions TEXT DEFAULT '',
  model_training BOOLEAN NOT NULL DEFAULT TRUE,
  plugins_connected JSONB NOT NULL DEFAULT
    '{"google_drive":false,"gmail":false,"google_docs":false,"notion":false,"firecrawl":false,"tavily":false,"cloudflare":false,"github":false,"netlify":false,"supabase":false,"slack":false}'::jsonb,
  salt TEXT NOT NULL,
  theme TEXT DEFAULT 'Neon Black',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Case-insensitive uniqueness is the single username uniqueness rule.
ALTER TABLE public.user_profiles
  DROP CONSTRAINT IF EXISTS user_profiles_username_key;
ALTER TABLE public.user_profiles
  DROP CONSTRAINT IF EXISTS user_profiles_openrouter_key_key;
ALTER TABLE public.user_profiles
  DROP CONSTRAINT IF EXISTS user_profiles_tavily_key_key;

CREATE UNIQUE INDEX IF NOT EXISTS uq_user_profiles_lower_username
  ON public.user_profiles (lower(username));
CREATE UNIQUE INDEX IF NOT EXISTS uq_user_profiles_lower_auth_email
  ON public.user_profiles (lower(auth_email))
  WHERE auth_email IS NOT NULL;

ALTER TABLE public.user_profiles ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can view their own profile" ON public.user_profiles;
DROP POLICY IF EXISTS "Users can insert their own profile" ON public.user_profiles;
DROP POLICY IF EXISTS "Users can update their own profile" ON public.user_profiles;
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
      SELECT 1 FROM public.user_profiles AS up
      WHERE pg_catalog.lower(up.username) = pg_catalog.lower(pg_catalog.btrim(username_to_check))
    )
  END;
$$;

REVOKE ALL ON FUNCTION public.check_username_available(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.check_username_available(TEXT) TO anon, authenticated;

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

-- Account deletion is performed by the authenticated Cloudflare Worker endpoint.
-- Supabase Auth deletion cascades to user_profiles; Worker separately purges D1.
NOTIFY pgrst, 'reload schema';
