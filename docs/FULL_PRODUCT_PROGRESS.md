# Full-product implementation and verification status

Specification: Product and Technical Plan. Explained Guide excluded by user direction. **Marketplace excluded.** Android + Supabase; Vercel/Drive are not runtime requirements. Current source version: **0.4.0+40**.

## Implemented in source and deployed backend
| Area | Implementation |
|---|---|
| Premium app shell | Start/League/Me; deep-green glass components; dark/light/system; reduced-motion and scroll-safe forms |
| Recording | Native foreground service, notification Finish, pause/resume sensor and location control; step/GPS filtering; separate observed walking vs nonpaused active time |
| Persistence | Explicit nondestructive Room migrations v1→v2→v3→v4→v5; native account ownership committed with start; internal-private atomic GPX writes; legacy GPX relocation; checkpoints; interrupted-walk recovery; terminal record drains pending writes |
| Accounts | Email/password, confirmation/recovery Android callbacks, recovery-code/copied-link fallback, refresh, Keystore tokens; backups disabled; account export/deletion |
| Private fitness | Local originals/GPX plus private cloud summaries; Today/Week/Month, optional goal/weight/age band, snapshot/versioned active calorie estimate, private permanent achievements |
| Sync | Room originals are account-bound durable work items; acknowledgement markers; foreground/timer reconnect attempts; idempotent summary and receipt keys; no automatic adoption of guest/another account's old walks |
| Referee | Server-issued start tickets, versioned rules, UTC/elapsed/step/accuracy/mock checks, same-cell endpoint geometry, exclusion circles, conservative gap/overlap handling, caps, idempotent atomic awards |
| Territory | Genuine resolution-9 H3 review tool; operator-reviewed polygons only; single-owner PK and global transaction lock; neutral/release/takeover rules; seven-day linear decay; owned-cell names/colors |
| League | Weekly ranked-minute board, independent 28-day season ledger and previous-season board; >=30-minute ownership/style publication in hourly buckets; hourly decay; no public routes/live locations/exact times |
| Safety | Adult competition opt-in independent of fitness; private zones; report/block/unblock; unsafe-area reports; service-only moderation/suspension/audit; local history deletion; diagnostics/help |
| Backend operations | Supabase RLS and explicit column/function grants, quotas, ticket retention, immutable rules registry, safe reviewed-cell admission |

## Remote changes
Only Terrasetp (`iaoqwxcyjkpvpqwoszih`) was modified. The user explicitly authorized deleting all legacy application data. The old public schema, eight legacy scheduled jobs and obsolete unauthenticated `map-api` function were removed. Managed schemas/extensions, existing Auth identities and existing storage were deliberately preserved. This is not a claim that all prior Auth/storage data was purged.

Migrations 001–014 are applied. 001 is a historical destructive bootstrap with a replay guard, **not** an upgrade procedure to rerun. Reconcile migration history before introducing CLI deployment. Email confirmation is enabled and the site/allowed callback is `io.terrastep.app://login-callback/`; refresh rotation is enabled. No private backend key is committed or shipped in Android.

## Executed validation
- CI **48822494018**: Dart analysis, existing Flutter tests, native GPS-policy tests and ARM64 APK build **passed** for the first integrated shell/referee change.
- CI **48823929235**: additional account/guest/large-text/reduced-motion tests, real rendered UI previews, H3 tool tests, analysis, native GPS-policy tests and APK build **passed** for the subsequent recovery/auth/privacy change.
- CI **48826193071**: Room v4, private fitness/personalization, product tests, analysis, native tests and ARM64 build **passed**. CI **48827514820** also passed internal-private/atomic GPX changes and readable-font captures. A subsequent fidelity audit removed legacy guessed altitude/speed fallbacks, added explicit sensor availability in Room v5, and made pending receipt progress visible before connectivity. The final build metadata identifies the validated source for those last changes.
- Live `final_regressions.sql` and `final_security.sql` passed after correcting repeating-decimal accumulation to fixed-point micro-points: per-user daily cap, season boundaries, malformed-separator replay, delayed territory styles, non-owner naming protection, permanent claim badge and all-table/function privilege checks. All 15 application tables have RLS; no anonymous table reads or RPC execution. No reviewed cells are enabled.
- `scripts/test_local_migrations.py`: executed actual additive SQLite SQL against preserved v1 fixture rows; legacy mock evidence defaults untrusted; ownership defaults null rather than adopting guest records. This is not Android instrumentation.
- `tools/pilot-cells`: 3 Node tests passed (genuine res9 boundaries, disabled-only admission, invalid/out-of-region input rejection).
- Live SQL `foundation_security.sql`: privilege/RLS smoke assertions passed.
- Live SQL `rls_two_accounts.sql`: executed as the authenticated database role; cross-account reads/updates/inserts and receipt/referee mutation attempts blocked as expected.
- Live SQL `referee_integration.sql`: accepted movement, neutral capture, replay idempotency, delayed publication, two-way blocking and account-deletion cascades passed.
- Live SQL `scoring_limits.sql`: per-cell cap, incumbent hysteresis/takeover, expiration release and private-zone rejection passed.
- SQL fixtures were explicitly rolled back. No synthetic walks or fake winners remain as pilot content.

## Remaining external acceptance gates — not represented as completed
1. **Reviewed pilot geography:** no actual walking cells are enabled. Only a local human review can determine public access and safety. Ranked APIs/UI are implemented but intentionally have no awarded live territory until that review.
2. **Email delivery:** custom SMTP is not configured in Supabase. Built-in email restrictions/rates may prevent general-user signup/recovery. A provider and controlled-email end-to-end checks are required before inviting users; email verification has not been disabled to mask this.
3. **Physical phone validation:** final-APK start/pause/notification finish, device interruption, permissions, screen-off tracking, offline reconnect, email callback, large text, local upgrade, GPX/share/export and battery/distance accuracy still require the target phone. The coding environment has no physical Android sensor/device access.
4. **Pilot operations/security:** provide an actual support/privacy contact, review infrastructure log/backup retention, run genuine simultaneous HTTP challenger/load tests, test Android Room migrations on-device, and review implicit custom-scheme auth before external/commercial release. SQL locking/PK enforce single ownership; sequential transaction tests are not a claim of a completed load study.

## Deliberate limits
- No Marketplace, payments, chat, real-time opponent tracking, team economy, iOS/web port or unimplemented future-feature tabs.
- Personal cloud backup stores summaries, not full GPX/route files. A reinstalled/new phone can restore the private summary; exact GPX stays on its original phone/export. This privacy/storage tradeoff is stated in the UI.
- A walk started fully offline has no server ticket: it remains valid private fitness but cannot earn territory. A ticketed walk may finish offline and upload within grace. Sensorless/uncertain movement remains fitness-only when evidence cannot pass the conservative referee.
- Estimates use a documented 3.8-MET adult 19–59 model, snapshot weight and observed GPS walking time; they are hidden without optional inputs and never score. Old records are not silently recalculated.
- Exact evidence is not persisted in application tables; provider/network/database logs have separate operator retention. Derived cell contributions are service-only. This is not a promise of vendor-log erasure or perfect anonymity/anti-cheat.
- Debug evaluation signing can differ between CI and local installations. Export GPX before uninstalling. Stable production signing/store compliance are not completed commercial deliverables.

See `PILOT_OPERATIONS.md` for activation, moderation, retention and the phone checklist. Historical milestone documentation remains for architecture/history, not current scope.

The final data-fidelity pass stores real fix timestamps/monotonic elapsed time, omits unavailable altitude/speed from GPX, treats legacy availability as unknown, and labels new walks generically rather than assigning an unobserved city. No invented elevation/speed is exported for new records. Legacy already-exported copies are not rewritten outside the app.

Public read-model cutoffs are floored to an hourly bucket after the 30-minute delay (effective wait 30–90 minutes), rather than exposing an exactly shifted acceptance instant to frequent polling. Cross-midnight evidence intervals are split proportionally into fixed Asia/Karachi day buckets without double counting; each bucket has independent daily caps and cannot cross the ticket's season ledger. The live midnight/publication-boundary regression passed.

## Final validated Android artifact
- Source: `91103823971b78dc28e8812f1ccbc6cfbc9a1255` (v0.4.0+40).
- Final CI: https://github.com/Nemat-commits/FYP/actions/runs/48829192280 — **SUCCESS**: guardrails, SQLite upgrade SQL checks, Dart analysis, Flutter/product/preview tests, H3 operator tests, native GPS-policy tests, ARM64 APK and publication.
- Artifact: `releases/terrastep-milestone30-arm64.apk` (historical filename), 91,052,431 bytes.
- SHA256: `7548ca65ca07fa754d485e817f753d6a35967d2b085357be7bbc8f5f7b461aa7`.
- Downloaded back via Git; checksum and ZIP integrity verified. Native DEX includes ownership, observed movement and measurement-availability fields. Actual readable Flutter-rendered guest UI captures are under `docs/screenshots/`; they are not claimed to be physical-phone screenshots.
- Backend-only migrations 013–014 and their rolled-back boundary tests were applied after that Android build; RPC contracts are unchanged. All 14 SQL migration files parse. Final project inventory has zero installed cells, activities, contributions, ownership/style rows: no synthetic fixture data was left live.
- The follow-up handoff commit changes backend SQL/tests/documentation only; it does not alter the validated Android application source. No merge into main or public production release was performed.

The implementation/build is delivered for evaluation. Full operational acceptance remains blocked by the human safety review, SMTP/email checks and real-phone checklist above; these have not been claimed as complete.

## Account and visual refinement follow-up
- Per user direction, physical walk/inbox/local-review acceptance is deferred until testers/reviewers are available. Earlier walks on the 30% APK are historical user evidence, not validation of this build.
- Validated replacement APK source: `f6c7a590df44bbd7257074f1b316c1da89198e1b`; CI run [48834028977](https://github.com/Nemat-commits/FYP/actions/runs/48834028977) **SUCCESS**, including Dart analysis, Flutter tests (Google choice, foreign callback rejection, expired PKCE rejection), native GPS policy and ARM64 packaging. Retrieved bot publication and verified SHA256 against `releases/SHA256SUMS`.
- Neutral charcoal/soft green surfaces, smaller corner radii, no motivational hero on Me, direct account/league/settings copy, and explicit Ready/Recording/Paused map status. Me/account Flutter-rendered screenshots visually inspected after the build; physical-device visual acceptance remains deferred.
- Email sign-in/signup/recovery remain available; Google browser S256 PKCE sign-in and explicit existing-account linking are implemented. Verifiers use an isolated Keystore-encrypted vault, ten-minute expiry and linking owner checks; pending authorization is cleared on sign-out.
- Live provider audit: Google disabled, no OAuth client ID configured; manual linking disabled; SMTP absent. Owner dashboard setup is documented in `PILOT_OPERATIONS.md`. The connector cannot configure Google or SMTP, and credentials were not fabricated or requested in chat. Google end-to-end success and inbox delivery are NOT claimed.
- No unreviewed area was enabled. Ranked activation still requires real local safety review, as distinct from completing the software implementation.
