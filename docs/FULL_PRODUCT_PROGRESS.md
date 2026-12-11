# Full-product implementation status

## Scope
Product and Technical Plan is the source specification. Explained Guide is excluded by user direction. Full territory/league scope restored; Marketplace excluded. Vercel is not required for the native Android + Supabase architecture.

## Applied 2026-11-14
User explicitly authorized deleting all legacy application data in Terrasetp (`iaoqwxcyjkpvpqwoszih`). Applied migrations in `supabase/migrations/` through the Supabase connector:
- Removed the legacy public schema (commerce/admin/territory relations and application functions), including its dependent auth signup trigger.
- Removed eight scheduled jobs referencing the old application. Left the harmless keepalive job.
- Preserved Supabase-managed schemas, installed extensions, existing auth identities and storage. This is an application-schema reset, not a claim that all storage objects or auth accounts were purged.
- Created private profiles, self-reported activity summaries, server-only verification receipts, reports, blocks and private exclusion zones.
- Recreated signup trigger and backfilled private profiles for existing auth identities.
- Activity inserts create an explicitly pending receipt, never competitive awards.
- Enabled RLS on all six tables. Applied explicit column grants on profile edits; no client mutation grants on receipts. Hardened trigger-function execution grants.

## Validation performed
Executed `supabase/tests/foundation_security.sql` assertions against the live project successfully: RLS enabled, anonymous SELECT disallowed, member receipt mutation disallowed, trigger functions not API-executable. This is a privilege/schema smoke test, not two-account adversarial integration coverage.

## Not implemented yet
Premium Flutter UI, account/recovery/deletion flows, durable account-bound sync/outbox, evidence validation, reviewed H3 pilot cell dataset, atomic competitive ownership, delayed publication, seasons/leagues, export and full privacy settings. Existing native tracker/source is unchanged. No new APK built. No claims of complete-product or field validation.

Ranked play must remain unavailable until a reviewed Abbottabad pilot, server evidence validation, atomic award transaction, retention enforcement and privacy-safe delayed read models exist. Client summaries must never authorize competitive awards.

## Next validation gates
Two-account RLS tests with rollback fixtures; offline/retry/idempotency tests; deterministic evidence/referee unit tests; concurrent cell challenger transaction tests; 30-minute public delay and block filtering tests; account deletion/retention tests; pinned Flutter analyze/widget/native tests; physical-device tracking and accessibility checks.
