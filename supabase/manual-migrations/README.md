# Manual Supabase Migrations (Do Not Auto-Execute)
<!-- Documented manual-only migration policy and version conflict resolution [Commented by: Google AI Studio on 03/12/2026 15:18] -->

Files in `supabase/manual-migrations/` are **optional, destructive, or operator-gated SQL scripts** intentionally excluded from `supabase/migrations/` so they can never run automatically during standard Supabase CLI / CI migration sequences.

## `20261104_deprecate_legacy_email.sql`

- **Action**: Runs `ALTER TABLE public.user_profiles DROP COLUMN email CASCADE;`.
- **Why moved**:
  1. It is explicitly marked as an optional future deprecation proposal, not an automatic schema migration.
  2. It previously shared the `20261104` version prefix with `supabase/migrations/20261104_reconcile_production_schema.sql`, creating an ambiguous/duplicate migration version conflict in `supabase/migrations/`.
  3. Keeping `20261104_reconcile_production_schema.sql` in `supabase/migrations/` preserves the existing `20261104` version identifier in case it is already recorded in production `supabase_migrations.schema_migrations`.
- **Execution requirements**:
  - Requires explicit engineering and DBA review and sign-off before execution.
  - Requires a verified database backup/snapshot prior to execution.
  - Confirm that no reporting, support, or legacy lookup workflows depend on `public.user_profiles.email`.
  - Execute manually via an approved maintenance window; **never move this file back into `supabase/migrations/`**.
