# Terrastep — Supabase implementation, guided Google setup and second review

## 1. Purpose and evidence labels

This is the consolidated handover record for the Supabase work, the setup we walked through together, and the second-pass checks requested after Google sign-in began working. It is not a claim that every phone, account flow or safety scenario has passed.

Evidence labels used below:

- **Executed earlier:** recorded implementation/deployment or test from this development session.
- **Rechecked:** actually executed again during this second review.
- **User confirmed:** observed by the owner on their device/dashboard; not independently reproduced by this agent.
- **Source review:** inspected implementation; does not substitute for a runtime test.
- **Pending:** no adequate execution evidence yet.

No OAuth client secret, SMTP password, access token, refresh token, recovery code, private email address or personal route is included here. The project identifiers and callback URLs below are identifiers, not credentials.

## 2. Project and architecture

| Item | Value / responsibility |
|---|---|
| Supabase project | Existing **Terrasetp** project |
| Supabase project reference | `iaoqwxcyjkpvpqwoszih` |
| Supabase API origin | `https://iaoqwxcyjkpvpqwoszih.supabase.co` |
| Google Cloud project selected by owner | `terrastep-517417` / TerraStep |
| Mobile application | Flutter UI with native Android Kotlin recorder |
| Authentication | Supabase Auth: email/password and Google browser OAuth |
| Private activity storage | Android Room/local GPX originals; private summary backup in Postgres |
| Competitive authority | Restricted Postgres referee functions; never client-awarded cells |
| Frontend hosting | No Vercel hosting required for this native architecture |
| Current validated app source | `f6c7a590df44bbd7257074f1b316c1da89198e1b` |
| Validated Android run | https://github.com/Nemat-commits/FYP/actions/runs/48834028977 |

This document's filename and migration date prefixes are not a reliable deployment timestamp. Use Git history, workflow IDs and provider audit records for chronology.

## 3. What the agent changed in Supabase

### 3.1 Authorized legacy reset

**Executed earlier, with explicit owner authorization.** The owner stated the old application/commerce/admin data was disposable and authorized its removal.

- Reset the old application `public` schema and installed the Terrastep foundation.
- Preserved Supabase-managed Auth/Storage schemas and installed extensions rather than destroying the project.
- Removed eight legacy application jobs named in migration 001: `prune-decayed`, `refresh-lb-global`, `refresh-lb-local`, `ensure-partition`, `drop-old-events`, `vortex-expire-reservations`, `vortex-refresh-facets`, `vortex-inventory-aging`.
- Removed the obsolete unauthenticated `map-api` Edge Function.
- Retained the pre-existing `keepalive` job.
- Did not add a Marketplace or restore commerce features.

**Never replay `202611140001_reset_foundation.sql`.** It is a destructive historical bootstrap, not an update. Its current guard refuses to run over an installed verification-receipt foundation. The prior authorization is not a reason to reset the now-used application again.

### 3.2 Migration-by-migration record

These 14 repository migrations were applied during implementation. Later changes deliberately build on earlier definitions; reading migration 003 alone does not describe the final referee.

| File suffix | Implemented purpose |
|---|---|
| `001_reset_foundation` | Private profiles/activities/receipts/reports/blocks/exclusion zones; Auth profile creation trigger; RLS; restricted grants; authorized reset. |
| `002_function_grants` | Removed inherited/default RPC execution privileges, including explicit per-role defaults; trigger functions are not API endpoints. |
| `003_referee` | Pilot cells, online start tickets, contributions, unique seasonal ownership, ownership snapshots, server verification, delayed map/league RPCs and hourly decay. |
| `004_account_deletion` | Authenticated self-deletion RPC, with dependent data removed through defined cascades and identity references handled by foreign keys. |
| `005_operations` | Suspension and service-only moderation audit/RPC; protected moderation columns; submission/report quotas; ticket-retention job. |
| `006_referee_hardening` | Monotonic timestamp/elapsed-time high-water preservation; oversized-evidence receipt handling; disabled-cell filtering improvements. |
| `007_private_ranked_export` | Authenticated self-export of otherwise restricted ranked data. |
| `008_personalization` | Avatar palette, private own-territory lookup, owner-only names/colors and delayed territory styling. |
| `009_fitness_and_rules` | Optional fitness metadata and private badges; immutable versioned rules tied to tickets/contributions/receipts. |
| `010_final_invariants` | Six-decimal fixed-point contribution amounts; disabled-owner cleanup; competition eligibility for styling; style inclusion in private export. |
| `011_receipt_consistency` | Count newly acquired cell identities rather than a net ownership-count difference; clamp time-decay weight to the range 0–1. |
| `012_pending_explanation` | Explain the pending receipt while evidence has not yet received a server decision. |
| `013_batched_publication` | Hourly public cutoff buckets after a 30-minute minimum delay; effective publication wait approximately 30–90 minutes. |
| `014_day_boundary_attribution` | Proportional split of eligible intervals at Asia/Karachi midnight, independent daily caps, and no attribution into the wrong ticket season. |

Migration history warning: connector-applied migration versions need reconciliation with local CLI history before any future `supabase db push`. Do not assume filename timestamps equal managed migration-history versions. Several migrations replace expected function text and depend on ordering; parse success alone does not prove that every text replacement matched a future edited definition.

## 4. Data model and access boundaries

The second review found **15 public application tables**, all with RLS enabled and no anonymous SELECT privilege:

| Table | Intended use / exposure |
|---|---|
| `profiles` | Own private account/preferences; limited public identity via filtered read RPCs. Clients cannot update suspension. |
| `activities` | Own self-reported summary backup; not competitive evidence by itself. |
| `verification_receipts` | Own server decision; clients cannot fabricate/update decisions. |
| `player_reports` | Submit/read own reports; moderation resolution is not client-writable. |
| `player_blocks` | Own block relationships; public read models filter in both directions. |
| `privacy_zones` | Own sensitive-place exclusion circles; never public map features. |
| `pilot_cells` | Operator-installed geometry; ordinary clients do not administer cells. |
| `walk_tickets` | Server-issued ranked-start admission, restricted internal data. |
| `contributions` | Referee-derived ranked minutes; no direct client mutation. |
| `cell_owners` | Current authoritative ownership, unique per season/cell. |
| `ownership_versions` | Delayed publication snapshots, not public event timestamps. |
| `moderation_audit` | Operator/service-only moderation record. |
| `territory_styles` | Owner-controlled through an eligibility-checking RPC, not unrestricted writes. |
| `achievements` | Own private badges, server-awarded. |
| `rulesets` | Versioned rules, authenticated reads, no client mutation. |

Rechecked catalog results: **19 functions in `public`, zero executable by `anon`**. This count is a snapshot, not a permanent contractual number. Security-definer functions need both restricted grants and caller/ownership checks; the presence of RLS alone does not prove every function safe.

The app includes a publishable API key, as expected for a public mobile client. Security depends on Auth, RLS and function grants—not hiding that publishable key. No service-role key belongs in Android.

## 5. Ranked verification and privacy behavior

### Admission and evidence

- Private walking is independent of competition.
- Ranked starts require a signed-in adult participant with separate competition consent and an eligible online server ticket.
- Summary upload creates a pending receipt; evidence submission yields a verified, partially verified or rejected receipt.
- The referee checks point wall-clock/monotonic timing, GPS accuracy, mock flags, measured step progression, movement bounds, segment continuity, pilot geometry and personal exclusion zones.
- Paused/unobserved gaps are not bridged as if they were measured walking.
- Replay/idempotency is keyed by user and activity client ID; retries must not award twice.
- Server adjudication is serialized with an advisory transaction lock, and seasonal cell ownership has a unique key. This is not a substitute for a concurrent HTTP load test.

### Rules v1

- One point per eligible moving minute, represented to six decimals.
- Maximum six points per cell per day and 45 per participant per day.
- Day/week calendar: `Asia/Karachi`.
- Influence decays linearly over seven days; weight is clamped to 0–1.
- Neutral capture threshold: two points; release below one.
- Challenger takeover margin: incumbent score plus `max(2, 20%)`.
- Seasons: independent 28-day ledgers anchored at `2026-11-02 00:00:00+05`.
- Offline ranked acceptance is constrained by the ticket, activity bounds, 24-hour upload window and season finalization/grace checks. Do not advertise unlimited offline ranked acceptance.
- Fitness weight/calorie estimates never multiply competitive credit.

### Public visibility and sensitive data

- Map/league expose delayed results, not exact routes or live opponent locations.
- Hourly publication buckets enforce at least a 30-minute delay and reduce exact acceptance-time inference; they do not make participation anonymous.
- Territory names/colors obey the delayed owner/style read model.
- Current read APIs apply competition eligibility and two-way blocks.
- Raw evidence is an RPC payload, not a persisted application route table. Provider/API/database logs require a separate retention audit; no universal 72-hour log-erasure claim was established.
- Local GPX remains private to the app until exported/shared. Copies shared by users cannot be remotely revoked.
- Suggested exclusion radius is 300 m; exclusions are a privacy aid, not a guarantee that public results reveal nothing about a participant.

### Active jobs, rechecked

| Job | Schedule | State |
|---|---|---|
| `keepalive` | `0 */6 * * *` | Active |
| `terrastep-hourly-decay` | `0 * * * *` | Active |
| `terrastep-ticket-retention` | `15 * * * *` | Active |

The retention job deletes old start tickets after 72 hours. That is not the same as a 72-hour ranked upload entitlement, and not a verified infrastructure-log retention policy.

## 6. Authentication setup performed earlier by the agent

Earlier configuration enabled email/password signup with email confirmation, disabled phone signup, configured one-hour JWT expiry, refresh-token rotation with a ten-second reuse interval, and restricted Android redirects. See the earlier deployment/runbook record for the configured baseline. These values have not all been re-fetched during this review.

The client supports email/password registration/login, password recovery, Android callback handling, secure native session persistence and account deletion. Session tokens are stored through an Android Keystore-encrypted vault rather than ordinary Flutter preferences.

Before the guided owner setup, the live Auth configuration had Google disabled, no Google client configured, manual linking disabled and no custom SMTP. Those were the observed *historical* values, not a claim that Google remains disabled now.

## 7. What we walked through together: Google setup

### 7.1 Cloud Shell project selection

The owner ran read-only commands listing the active account, selected project and available projects. There was initially no selected project. We chose the already-existing TerraStep project rather than creating another or enabling billing:

```bash
gcloud config set project terrastep-517417
gcloud projects describe terrastep-517417 \
  --format="table(projectId,name,lifecycleState)"
```

Standard `gcloud` commands were not presented as a supported way to create the regular Google OAuth web client. We switched to the supported dashboard workflow for that part.

### 7.2 Google Auth Platform

Instructions given to the owner:

1. Open Google Auth Platform in the selected project.
2. Configure Terrastep branding/contact details and an External audience where appropriate.
3. Keep the consent app in Testing initially and add intended test accounts.
4. Create an OAuth client with application type **Web application**, not Android, for the Supabase browser flow.
5. Use the name `Terrastep Supabase`.
6. Leave JavaScript origins empty for this native browser flow.
7. Set the authorized redirect URI exactly to:

```text
https://iaoqwxcyjkpvpqwoszih.supabase.co/auth/v1/callback
```

The owner confirmed **“client created.”** We did not create an unnecessary second project or purchase a service.

### 7.3 Credentials and provider enablement

Instructions given to the owner:

1. Open the project's Supabase Authentication → Sign In / Providers → Google.
2. Enable Google.
3. Paste the Google client ID and client secret directly into their provider fields.
4. Leave skip-nonce-checks and allow-without-email options off.
5. Save.

When a missing secret was discussed, we explained the distinction between a Google credential and the Supabase destination field, checking the client type, using a locally downloaded credentials file if available, or generating a new secret when necessary. No secret was requested in chat. A reset can invalidate old integrations and must not be done casually.

The owner did not provide a credentials file to the repository, and this report does not reproduce credential values.

### 7.4 Android redirect versus Google redirect

The Android app redirect is different from Google's HTTPS callback:

```text
io.terrastep.app://login-callback/
```

It belongs in Supabase's redirect allowlist. The HTTPS URL belongs in the Google OAuth client. They must not be swapped.

### 7.5 Manual account linking

The initial instruction was too vague; it was clarified:

- Look in Supabase Authentication → Configuration → Sign In / Providers.
- Look for the global User Signups section, **outside** the Google provider panel.
- Enable Allow/Enable manual linking and save.
- If the dashboard layout differs, inspect a credentials-redacted screenshot rather than guessing repeatedly.

The owner replied **“done.”** This is owner-reported completion of the configuration step, not proof that an existing account was successfully linked without changing identity.

### 7.6 Reported outcome

The owner now explicitly reports **Google sign-in is working**. Record this as a successful owner-observed Google login, not a pending provider setup.

It does not by itself prove account linking, process-death recovery, token refresh, cancellation handling or all devices. Those cases have separate entries below.

## 8. Google implementation and critical source review

Implemented in `lib/services/cloud_service.dart`, Android `MainActivity.kt` and `security/SessionVault.kt`:

- Google browser OAuth with S256 PKCE.
- A random verifier generated with native `SecureRandom`, encrypted in a separate Keystore-backed pending-auth vault.
- A ten-minute local pending-attempt lifetime.
- Code exchange through Supabase; no Google client secret in the APK.
- Explicit linking through Supabase's authenticated identity-authorize endpoint.
- A linking owner check before accepting a returned session.
- Pending authorization cleared during sign-out.
- Email flows remain separate choices in the account UI.

### Findings needing further attention (not silently marked fixed)

| Finding | Severity / consequence | Required follow-up |
|---|---|---|
| OAuth callback errors are stored in `syncError`; the account screen primarily renders its own `_message`. | Medium UX: cancellation/exchange failure may not be clearly explained on the current screen. | Add a directly observable auth-result state and test cancellation/error visibility, not just internal error text. |
| Callback deduplication is an in-memory last-link string, not an explicit in-flight authorization lock. | Medium robustness: simultaneous duplicate deliveries deserve deterministic testing. | Test duplicate native/resume callbacks, failed exchange retry and exactly one session transition. |
| Callback matching checks scheme/host, not every path/port/query combination; error-only callbacks do not immediately clear the pending verifier. | Defense-in-depth / state hygiene. PKCE still protects code exchange. | Tighten callback shape validation and define pending-attempt cleanup for cancellation/error. |
| Pending attempt expiry uses device wall-clock time. | Robustness: clock rollback/future timestamps need tests. | Reject invalid/future metadata and consider a monotonic-age bound where process-lifecycle semantics permit it. |
| `_saveSession` notifies listeners before subsequent profile loading/cache clearing. | Account-switch UI consistency needs explicit testing; no data leak demonstrated in this review. | Exercise account A→B, slow profile load and callback while screens mount/unmount. |
| Email callbacks still use implicit tokens/custom URI handling, distinct from Google PKCE. | Commercial hardening: another Android app can claim a custom URI scheme. | Move to verified HTTPS App Links/PKCE where supported and commission security review. |
| Malformed numeric evidence can raise a SQL cast error, while oversized evidence has a receipt path. | Error classification/retry behavior needs improvement; invalid evidence must never award credit. | Add malformed-type/oversized payload tests and distinguish permanent validation errors from transient sync failures. |
| Several SQL tests used nullable comparisons in `IF` assertions. | Test reliability defect, not a demonstrated scoring exploit. | **Fixed in this review:** use explicit NULL checks / `IS DISTINCT FROM` in boundary, referee and final-regression assertions. |

These findings mean “Google login works” should not be expanded into “all authentication flows are fully reviewed.” No app-source fix for the open findings is claimed by this documentation/test-only change.

## 9. Second-pass test executions

### 9.1 Actually re-executed against the live database

Synthetic records were created only inside `BEGIN … ROLLBACK` transactions. Tests do not send signup emails or sign in as an actual participant. The RLS test explicitly switches to the `authenticated` database role; verifier tests execute the function under a test subject claim as the migration owner, so they validate referee logic but are not end-to-end HTTP authorization tests.

| Test | Result this review | Evidence / scope |
|---|---|---|
| All application tables have RLS; anonymous SELECT absent | PASS | Catalog inspection: 15/15 tables. |
| Anonymous RPC execution absent | PASS | Zero executable public-schema functions for `anon`. |
| No direct authenticated writes to server results | PASS | `final_security.sql` assertions re-executed. |
| Moderation columns protected | PASS | Suspension UPDATE/report resolution INSERT not granted. |
| Referee hardening markers present | PASS | Fixed-point, monotonic high-water and acquired-cell identity definitions inspected by assertions. Markers alone are not exhaustive semantic verification. |
| Account A cannot read account B's private activities | PASS | `rls_two_accounts.sql` re-executed under authenticated role. |
| Account A cannot edit B's profile or insert B's activity | PASS | Zero affected rows / privilege rejection. |
| Client cannot write verification status or call ownership recompute | PASS | Actual insufficient-privilege assertions. |
| Midnight split: positive credit, two day buckets when same-season | PASS | Strengthened NULL-safe `day_and_publication_boundaries.sql` executed. |
| Fresh style hidden; aged snapshot/style visible | PASS | Fresh versus 91-minute-old fixtures. |
| Delayed league and map agree on published test identity | PASS | Same rolled-back boundary fixture. |
| Zero measured steps despite GPS movement | PASS: rejected | New negative-evidence suite. |
| Mock-location flag | PASS: rejected | New negative-evidence suite. |
| Poor GPS accuracy | PASS: rejected | New negative-evidence suite. |
| Backwards monotonic timestamps | PASS: rejected | New negative-evidence suite. |
| Every point begins a different segment | PASS: rejected | No fabricated interval bridging. |
| Movement outside installed pilot geometry | PASS: rejected | Private fitness preserved. |
| Missing ranked ticket | PASS: rejected | Private fitness preserved. |
| Missing competition consent | PASS: rejected | Private fitness preserved. |
| Movement covered by a private exclusion zone | PASS: rejected | No contributions. |
| Empty evidence array | PASS: rejected | No invented movement. |
| Retry each of the ten rejected submissions | PASS | Exact same receipt returned; zero awarded cells/contributions; private summary still present. |

New regression source: `supabase/tests/second_review_negative_evidence.sql`. This is 10 negative scenarios, each also asserting replay consistency and private-data preservation—not a claim of 10 complete field walks.

Final cleanup query returned zero remaining review activities, zero synthetic `@example.invalid` Auth users and zero pilot cells. Local scope guards and SQLite migration-preservation checks also passed; all three H3 tool tests passed. SQL parsing passed for all 14 migrations and all eight test files. Parsing is not execution: the tightened positive referee/final-regression files were parsed but not re-executed in this review; their earlier results remain historical evidence.

### 9.2 Earlier test evidence, not all repeated this turn

Earlier successful live suites covered neutral capture, idempotent positive replay, daily/per-cell caps, malformed-separator replay protection, ownership takeover/decay, private style export, blocking and deletion cascades. Their sources remain in `supabase/tests/`.

The successful Android CI run linked above covered Dart analysis, Flutter tests, native GPS-policy tests, H3 operator tools and ARM64 packaging. Existing Google tests cover distinct Google/email choices, rejecting a foreign callback and rejecting an expired pending attempt. They do **not** run a real Google browser sign-in.

The phone sign-in result is the owner's direct observation, which complements—not duplicates—these automated tests.

## 10. UI and interaction review matrix

The rendered Me/account screenshots were visually inspected in the preceding UI refinement. The palette was changed to neutral charcoal/muted green, corner radii reduced, motivational hero copy removed from Me, and map status changed to Ready/Recording/Paused. This is a visual revision, not proof of universal “premium” quality.

| Element / scenario | Review status and next case |
|---|---|
| Start screen / live map | Source-reviewed; test real map load failure, permissions denied/permanently denied, weak GPS and small-screen control overlap. |
| Start/Pause/Resume/Finish | Native policy tests exist; verify screen-off behavior and notification finish on the new build with a real phone. |
| Me / history | Real rendered guest view inspected; test long names, thousands of records, export failure and interrupted sessions. |
| League | Honest empty/disabled-pilot state implemented; test long names, ties, previous season, report/block and slow refresh. |
| Email account UI | Validation tests exist; real confirmation/recovery delivery and expired-link interactions remain pending. |
| Google button | Owner confirms login works; test cancellation, browser unavailable and consent denied. |
| Link Google | Owner reports configuration enabled; runtime same-user-ID/history test still pending. |
| Settings / privacy | Test every destructive confirmation, block/unblock, opt-out, exclusion editing, sign-out while sync is busy and failed exports. |
| Light/dark/system | Theme implementation exists; real-device outdoor contrast and all state combinations not signed off. |
| 200% text / screen reader / reduced motion | Some widget coverage exists; complete page traversal and TalkBack focus order remain pending. |
| Loading/offline/server error states | Must remain actionable and not imply lost walks; callback-error visibility is a specific open finding above. |

Do not populate screens with invented winners, routes or fake activity to make them appear finished. Use isolated fixtures in tests, clearly separate from real pilot data.

## 11. SMTP: discussed, not completed

Custom SMTP was absent at the earlier configuration audit. We explained that Google sign-in does not require SMTP, but email confirmation and password recovery require reliable mail delivery.

The owner was asked whether a domain and sending provider already exist. No provider/domain/SMTP completion was supplied in the conversation, so this report does not invent one or claim inbox delivery.

Remaining owner setup:

1. Choose an SMTP provider and approved sender; evaluate cost/limits before purchase.
2. Verify the domain/sender and required DNS records (SPF/DKIM and provider-recommended DMARC).
3. Enter sender name/email, host, port, username and password directly in Supabase SMTP settings.
4. Keep email confirmation enabled; do not weaken verification to make a test pass.
5. Send confirmation and password recovery to controlled inboxes; check spam, link expiry, used links and app return.
6. Record successful delivery without saving codes, tokens or raw callback URLs in Git/chat.

No SMTP credentials were requested or committed. No new paid plan was enabled by the agent.

## 12. Pilot geography and operational limits

Rechecked live inventory: **zero pilot cells installed; zero enabled/reviewed cells**. No synthetic safety fixture is deployed as a real Abbottabad cell.

Candidate tooling under `tools/pilot-cells/` generates genuine H3 resolution-9 disabled rows from a public-area polygon. It does not decide whether land is public or safe. Local reviewers must check permission, homes/sensitive sites, road crossings and operating hours before specific cells are enabled. See `PILOT_OPERATIONS.md` for the workflow.

The owner explicitly deferred new physical walks and local review until testers/reviewers are available. Previous walks on the old 30% APK remain historical feedback, not acceptance of the new recorder/sync implementation.

No ordinary participant's account, private summary or route was exported during this review. No live schema/data mutation was deployed by this second-pass audit; temporary test writes were rolled back.

## 13. How to reproduce safely

Local checks:

```bash
python3 scripts/check_milestone_scope.py
python3 scripts/test_local_migrations.py
npm ci --prefix tools/pilot-cells
npm test --prefix tools/pilot-cells
```

Pinned Flutter/Java CI is the authoritative Android compile/test path in this workspace. Do not upgrade Gradle or disable validation as a workaround.

For live SQL, run each **complete** test file as an authorized migration owner, preferably in staging. Maintain `BEGIN`/`ROLLBACK`, inspect fixture IDs for collisions and never remove rollback. `final_security.sql` is assertion-only. Do not paste bootstrap migration 001 into the SQL editor. Do not paste access tokens into commands for convenience.

Relevant sources:

- `supabase/migrations/` — ordered schema/referee source.
- `supabase/tests/` — security, two-account isolation, referee, scoring and second-review cases.
- `lib/services/cloud_service.dart` — REST/Auth/sync behavior.
- `android/app/src/main/kotlin/com/terrastep/fyp/MainActivity.kt` — browser launch/callback and PKCE preparation.
- `android/app/src/main/kotlin/com/terrastep/fyp/security/SessionVault.kt` — encrypted native persistence.
- `test/google_auth_test.dart` — current automated Google-related cases.
- `docs/PILOT_OPERATIONS.md` — operator instructions.
- `docs/FULL_PRODUCT_PROGRESS.md` — cumulative implementation/build record.

## 14. Current conclusion

Google sign-in is **working according to the owner**. The backend's second-pass security, isolation, publication-boundary and ten negative-evidence cases passed. SQL assertion reliability was improved. The requested detailed record now separates agent changes, owner actions, historical evidence, fresh executions and unverified claims.

This is not a complete acceptance sign-off. Explicit account linking, robust OAuth failure UX, SMTP delivery, current-build physical GPS/offline/reconnect behavior, full accessibility/visual traversal and locally reviewed safe cells still need the follow-ups above. Preserve that distinction in any demonstration, report or release notes.


## Audit-remediation follow-up — 14 November 2026

See `docs/AUDIT_REMEDIATION.md` for the consolidated evidence and remaining limitations. Live backend now includes privacy/referee review 015, corrected league read model 016 and exact-boundary season finalization 017. Live rollback privacy, league metadata and late-finalization/replay checks passed. No reviewed pilot cells were enabled and no synthetic fixtures remain.

Backend CI **48921568628** passed complete migration replay, SQL regressions and actual independent-connection referee races. Android CI **48921568507** passed analysis, widgets, ARM64 compilation and native tests; APK source **4cb3919f5fdf0e51911c6b3d27d109eb77d1b54f**, published **0357b3d**. SHA256 checked locally. No device acceptance is claimed. SMTP delivery, production signing, verified HTTPS App Links, attestation and physical accuracy/battery tests remain unresolved.

**Migration history caution:** live migrations were connector-named and the corrected league read model used two live changes. Reconcile recorded history before future CLI `db push`; do not reset the database or replay the historical obsolete-data deletion.
