# Pilot operator runbook

## Services and deployment
Android talks to Supabase Auth and RLS-protected REST/RPC endpoints directly. No separate Vercel deployment is needed. Current project: **Terrasetp**, ref `iaoqwxcyjkpvpqwoszih`.

Migrations 001–014 in `supabase/migrations/` have been applied through the connector (later additions must be checked against progress documentation). **001 is a destructive historical bootstrap, not an upgrade script.** It now refuses to run over an installed foundation. Do not blindly run `supabase db push` against this project or replay the reset; reconcile the connector's migration history first. All upgrades after the initial reset are additive/function-hardening changes. Managed auth/storage and installed extensions were preserved. The obsolete unauthenticated `map-api` Edge Function was removed.

## Email setup
Auth dashboard: https://supabase.com/dashboard/project/iaoqwxcyjkpvpqwoszih/auth/providers
Email templates: https://supabase.com/dashboard/project/iaoqwxcyjkpvpqwoszih/auth/templates

Use email verification, email/password login, refresh rotation and the Android redirect `io.terrastep.app://login-callback/`. No web server/localhost callback is needed. Custom SMTP is not configured as of implementation: the built-in sender may restrict recipients and throughput. Configure SMTP using the dashboard, not credentials in chat or Git, before a general pilot. Send confirmation and recovery emails to addresses you control and verify the links on the installed app. Recovery supports either the email's one-time code or copied Supabase recovery URL; expired/used links require a fresh email.

The mobile callback uses implicit email sessions with user validation against Auth and Keystore persistence. A verified HTTPS App Link / PKCE flow and an external security review are commercial hardening gates; custom URI schemes are not exclusive to one Android app.

## Google sign-in and account linking
The app provides Continue with Google and Settings → Link Google account. Browser authorization uses S256 PKCE with a cryptographically random verifier in a separate Android Keystore-encrypted vault, a ten-minute local expiry, and an owner check for linking. No Google client secret is shipped in Android. Email remains available independently.

At the pre-setup audit, Google was disabled, its client ID was absent, and manual identity linking was disabled. **Update:** the owner subsequently created the Google client, completed the dashboard steps and confirmed Google sign-in works. Manual linking setup was reported done; runtime linking still needs verification. See `SUPABASE_SETUP_AND_SECOND_REVIEW.md` for the chronology and fresh test results. The following is the setup procedure, not a claim that Google remains disabled. These cannot be fixed by inventing credentials. A project owner must configure the following in their own dashboards (never send secrets in chat):
1. In Google Cloud, create/configure an OAuth consent screen for Terrastep. Use an **OAuth web application** client for the Supabase browser flow; configure the authorized redirect URI `https://iaoqwxcyjkpvpqwoszih.supabase.co/auth/v1/callback`.
2. Add the client ID and secret to Supabase Authentication → Sign In / Providers → Google and enable it. While Google's consent screen is in testing, add the intended test accounts.
3. Enable Supabase's manual identity linking setting for the explicit Link Google account feature. Keep the app redirect allowlist restricted to `io.terrastep.app://login-callback/`.
4. Verify a new Google sign-in, browser cancellation, app restart during authorization and linking from an existing email account. Linking must retain the same user ID and private history. Do not unlink an account's last working sign-in method. Automatic same-email linking is governed by Supabase, not a client-side merge.

When the provider is unconfigured, the Google button explains that the provider is unavailable and offers email instead; it never claims a successful login. Google login is now owner-confirmed. Inbox delivery and explicit account-linking acceptance are not completed tests. No new service or paid plan was purchased.

## Safe-cell review
1. Review public walking corridors with local participants. Check access permission, road crossings, homes, sensitive sites, opening hours and exclusions. H3 geometry is not proof that a place is safe or public.
2. Draw a GeoJSON Polygon for a candidate area. Never use a person's recorded route/home as the review input.
3. Generate candidate SQL:
   ```sh
   npm ci --prefix tools/pilot-cells
   cd tools/pilot-cells
   node generate.mjs /path/to/candidate-area.geojson > candidate-cells.sql
   ```
   The tool uses genuine resolution-9 H3 boundaries, bounds the review region and writes **disabled** rows only. It does not deploy or mark them reviewed.
4. Inspect every cell against the access/safety review. Execute candidate SQL in the project's SQL editor. Enable only individual approved IDs with an explicit review time and documented organizer decision:
   ```sql
   -- Replace the ID with a real, locally reviewed candidate from the tool.
   update public.pilot_cells set enabled=true, reviewed_at=now(), name='Reviewed public walking area'
   where cell_id = 'ACTUAL_REVIEWED_H3_ID';
   ```
5. Check exclusion zones and public map/league states using two adult test accounts. Never seed fabricated user walks or winners into the live project.
6. To close an unsafe cell, set `enabled=false` for its actual ID and run `select public.recompute_ownership();`. Map/boards exclude disabled cells. Existing private activity remains fitness history.

No cells were marked reviewed by the coding agent. Rolled-back SQL test fixtures use synthetic polygons solely to test logic; they are not deployed pilot data.

## Moderation
Use Supabase's authenticated admin dashboard/SQL editor; there is intentionally no admin credential or service key in Android.
- Review `public.player_reports`, set `reviewed_at` and `resolution`. Safety concerns may have a null subject ID and describe an area/cell.
- Suspend only a real account selected from the report/profile record:
  `select public.moderate_player(<actual_uuid>, true, <documented_reason>);`
- Restore after review with the same RPC and `false`. Restoring does not silently opt someone back into competition.
- `moderation_audit` is service-only. Clients cannot lift suspension or edit resolutions.
- Public boards/maps hide opted-out/suspended identities and apply two-way block filtering. Nicknames/avatar palettes are public only through the league read model. Exact routes/live positions/times are not.
- Supply a real organizer/support contact before inviting participants. Resolve appeals and urgent safety concerns outside the game's normal report quota.

## Jobs, evidence and privacy
- `terrastep-hourly-decay`: recompute influence/ownership hourly.
- `terrastep-ticket-retention`: discard tickets older than 72 hours.
- Legacy commerce/territory jobs were removed. Harmless `keepalive` remains.
- Raw point evidence is a transient RPC payload, not an application table. Audit Supabase/API/database logging and set restricted infrastructure log retention separately; application SQL alone cannot promise vendor log erasure.
- Derived contributions remain service-only for season/audit calculations; ownership snapshots are published in hourly buckets after 30–90 minutes, without public timestamps. Previous seasons are isolated and stop accepting results after finalization.
- Private exclusion zones prevent future contribution credit; they cannot retract copies of previously observed public results. Opt-out hides the identity from current read APIs, but screenshots/exports held by others cannot be revoked.
- Account deletion removes Auth identity and cascades private activity, receipts, contributions, tickets, styles, badges, blocks/zones/reports. Historical ownership/audit identity references are nulled. Local app records/GPX/cache exports are removed. Exported Downloads/shared copies and provider backups/logs require their own retention policy.

## Reproducible checks
- `python3 scripts/check_milestone_scope.py`
- `python3 scripts/test_local_migrations.py` (executes the actual SQLite migration SQL; not Android instrumentation)
- `npm ci --prefix tools/pilot-cells && npm test --prefix tools/pilot-cells`
- Pinned Flutter analyze/tests and ARM64 build; native GPS-policy tests run in GitHub Actions.
- SQL tests in `supabase/tests/` intentionally use `begin ... rollback`. Run each complete file as the migration owner. Never remove rollback or copy synthetic fixture rows into the pilot.

## Phone acceptance checklist
- Install/update with compatible signing, preserving a v0.3.3 walk and GPX.
- Guest preview must not prompt for location until Locate/Start is chosen; permission denial must show an explanation, not a crash.
- Create/confirm/sign in/recover with a real controlled email. Reopen app after token expiry and offline. Ensure another account never acquires prior walks.
- Start online with adult competition consent, lock screen and walk outdoors. Pause: no saved movement. Resume creates a new segment. Finish in notification: GPS/sensors stop, GPX/summary persist.
- Airplane mode after start, finish offline, reconnect: original remains, receipt arrives once, later retries do not add score.
- Kill the process midway, reopen: checkpoint is recovered and labeled interrupted, no invented continuation.
- Compare seated GPS/zero-step periods and a measured route on the target Infinix and at least one other low-cost device. Record distance error, sensor gaps and battery cost. CI is not this evidence.
- With reviewed cells, test two concurrent challengers against the same cell, caps, grace and season boundary. Database PK/transaction lock enforce single ownership; genuine simultaneous HTTP load still needs field/staging validation.
- Check >=30-minute visibility, two-way blocks/unblock, opt-out, report handling, local/cloud exports and destructive deletion.
- Check 200% text, light/dark, reduced motion, poor signal, inaccessible GPS, long histories, screen readers and 48dp controls on a small phone.

Commercial release additionally needs stable production signing, store Data Safety/privacy disclosures, SMTP/support operation, infrastructure-log review, load/security review and pilot evidence. Do not call an untested APK production-ready.
