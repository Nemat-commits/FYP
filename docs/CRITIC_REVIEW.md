# FYP critic review — v0.4.5 baseline / 0.4.6 updater follow-up

## Verdict and scope honesty

**Provisional readiness score: 64/100. Suitable for supervised evaluation, not an
unqualified production release or a proven in-place update demonstration.**

The requested exhaustive, element-by-element semantic review is **not complete**.
This is a full tracked-file inventory with a substantive cross-layer critic review,
not a claim that every line, dependency, historical commit, binary or UI state has
been manually audited. [The per-file register](CRITIC_FILE_COVERAGE.md) accounts for
every tracked path and explicitly distinguishes READ, PARTIAL, INVENTORIED,
UNCHECKED and BINARY. Inventory or passing tests must not be described as semantic
approval. Unchecked work remains a review blocker, not a silent pass. This document
is intentionally a draft-review deliverable until those gaps and device acceptance
are closed. No merge is authorized by this report.

Score rubric (engineering judgment, not a security certification):

| Dimension | Score | Main deduction |
|---|---:|---|
| Architecture / separation of authority | 12/15 | Two gameplay models and two sync implementations |
| Security / auth / privacy / inputs | 12/20 | Claim admission/withdrawal differences; quotas and untested auth edges |
| GPS / H3 / offline durability | 12/20 | Good policy checks, no physical/lifecycle acceptance |
| Tests / maintainability / dependencies | 9/15 | Mock boundaries, no lockfile, incomplete manual coverage |
| Build / signing / update / repository delivery | 9/15 | Temporary signing and no successful device upgrade |
| UX / docs / demo presentation | 10/15 | Clearer UI, stale historical evidence and competing rule explanations |
| **Total** | **64/100** | **Provisional: unresolved checks can lower it** |

## Baseline established by commands

- Active branch: `arena/7c90ecbe-fyp`; main: `7215c440bc115d19ca98dc824284de9edc744cb6`.
- On arrival the sandbox had the released tree as a reconstructed dirty worktree
  against main. Staging and comparing **all paths** against fetched branch HEAD
  showed zero differences; a soft reset restored the correct branch history,
  without discarding or inventing source changes.
- Branch publication HEAD was `1c9c728`; released source/tag `v0.4.5` was
  `12721b0d43aa4b00923f694996cc0aeba892c275`; version `0.4.5+45`.
- Since that source tag: only publication of APK, checksum/build-info and two
  screenshots. No post-v0.4.5 source changes existed before this task.
- Main remains behind the branch's GPX backup, territory and updater work.
  GitHub PRs #2–#6 were merged; historical #1 remains open. There was no open PR
  from this active branch at the start. No PR was merged or closed in this work.
- Latest release API advertised exactly `terrastep-latest-arm64.apk` (95,557,313
  bytes), `SHA256SUMS` and `build-info.json`. The v0.4.5 body still mentioned
  “Supervisor test mode”; the release-note generator is corrected in this follow-up.
- Local released v0.4.5 APK checksum verified:
  `ceee6e597a084036af40b065b30e95324e63028af03361024909b86de68a039a`.
- Historical tags target source *before* the bot copies its new APK into Git.
  `git show v0.4.5:releases/...apk` therefore contains the previous artifact, not
  the v0.4.5 release attachment. Use release build-info/checksum, not the tag-tree
  binary, to identify historical distributions. This is a genuine provenance trap.
- Remote services reported dates later than the session's supplied review date;
  identifiers/commit hashes, not inferred chronology, are the evidence anchors.

## Critical rollout/demo blockers first

### B1 — Reliable in-place updates are still operationally blocked (P0 rollout)

**READ + release metadata:** `android/app/build.gradle: signingConfigs/buildTypes`,
`.github/workflows/build-apk.yml: Build ARM64 APK`, `releases/build-info.json`,
`docs/APP_UPDATES.md`. Missing signing secrets select ephemeral debug signing.
A later runner's key may differ, so the updater correctly refuses installation.
Do not turn off certificate checks or instruct users to uninstall their only data.

**Fix:** organiser configures one backed-up stable key using the existing local
PowerShell script; establish a baseline only after confirmed GPX backups. Produce
another higher build with that same key, install over it and confirm Room/GPX
preservation. No key/secret was generated, requested in chat or uploaded here.
A build passing signature verification proves APK validity, not cross-release
key continuity or successful device replacement.

### B2 — Complete physical end-to-end acceptance is absent (P0 demo evidence)

**READ:** `test/live_map_screen_test.dart` substitutes the Mapbox view;
`test/app_updates_screen_test.dart` mocks MethodChannel;
`scripts/test_local_hex.py` is a host geometry helper test.
There is no Android instrumentation/emulator installation workflow or real
GPS/two-phone evidence committed. Current unit tests cannot establish native HTTP
redirects, unknown-source settings, PackageManager behavior, Mapbox draw order,
OEM sensor batching or successful replacement preserving local records.

**Fix:** execute the matrix below with disposable test accounts and backed-up data.
No fake walks, ownership inserts or claims of physical accuracy are acceptable.

### B3 — The exhaustive semantic review is unfinished (P0 review approval)

**Evidence:** `docs/CRITIC_FILE_COVERAGE.md` lists the exact remaining paths,
including portions of MainActivity/cloud/map, older SQL and test/doc files and
upstream H3 internals. Generated/transitive packages and historical change semantics
are not fully audited. Score and automated successes are not a substitute.

**Fix:** complete the register's remaining semantic reviews and dependency/history
checks before calling this a complete audit or approving a production release.

## Prioritized findings

| ID | Priority / evidence | Finding and next action |
|---|---|---|
| F1 | P1, READ: `supabase/migrations/202611140019_supervisor_demo.sql:19–23`; `lib/ui/screens/live_map_screen.dart:_loadDemoTerritory`; `lib/services/cloud_service.dart:setDemoMode` | Any signed-in profile can join immediate-claim membership; map viewing joins automatically. Admission does not require the adult/competition consent used by ranked play. Turning the client switch off does not leave membership or withdraw existing shared claims. Separate view permission from publish consent server-side; define adult admission and withdrawal semantics before inviting users. Existing claims must not be silently deleted as an incidental updater change. |
| F2 | P1, READ: same migration `recompute_demo_ownership/get_demo_map`; `lib/ui/first_run_gate.dart`; Settings safety copy | Main map reads immediate pilot claims; League uses delayed/decaying ranked tables. Onboarding/privacy statements about delayed public results do not fully describe the immediate model. README and current acceptance instructions are clarified here, but in-app consent must be reconciled with backend rules. |
| F3 | P1, READ: `supabase/functions/demo-cells/index.ts:16,24,27` | Handler buffers `req.text()` before enforcing actual body length; Content-Length can be absent. Authenticated members can repeatedly register up to 256 new cells/request, with no application-level cumulative cell quota or explicit per-member rate limit in this handler. Stream-limit bytes, add cancellation/timeouts/quotas and retention. Do not infer a deployed gateway body limit without checking it. |
| F4 | P1, READ: `lib/ui/screens/league_screen.dart:_load`; `gpx_history_screen.dart:_refresh` | In-flight league result applies with only `mounted`, unlike owner-aware profile/map responses. A sign-out/account switch can leave an older request updating the visible board; history refresh also lacks request-owner/mode generation guards. Add owner/request-generation checks and a delayed-response regression. This is a UI stale-response risk, not evidence of an RLS bypass. |
| F5 | P1, READ: `.gitignore:pubspec.lock`; `pubspec.yaml`; `android/app/build.gradle`; Actions `uses:` tags | App lockfile is ignored; several direct Dart dependencies use ranges, Gradle transitive graphs and tagged Actions are not immutable/SBOM-recorded. Commit a generated lockfile with the pinned SDK, retain resolved dependency reports, pin action commits with a maintenance process. npm audit covers only operator H3 tooling, not the mobile supply chain. |
| F6 | P1, PARTIAL: `lib/services/cloud_service.dart:deleteAccount`; `MainActivity.kt:writeAuthSession`; `WalkRecorderService.kt:finishWalk` | Some account guards check RECORDING/PAUSED but omit SAVING, while other guards correctly include it. Deletion can begin while asynchronous save is in progress. Consolidate active-state policy and add save/account-deletion concurrency tests; do not claim a reproduced data-loss incident. |
| F7 | P1, READ: `WalkRecorderService.kt:handleIncomingLocation/persistSessionCheckpoint/onDestroy` | Asynchronous point/checkpoint jobs lack explicit storage-failure recovery at each launch; service IO scope is not canceled in onDestroy. Test disk-full/Room errors and service teardown ordering; design serialized writes and visible safe failure. Current migration SQL test is not a Room instrumentation migration test. |
| F8 | P1, READ: `scripts/publish_apk_release.sh`; historical tag/APK comparison | Old releases allow mutable assets and tag-tree APKs lag by one build. Follow-up refuses a different source for an existing version and records SDK-verified certificate provenance. Historical artifacts remain historical; document them rather than rewriting their history. Long-term move APK bytes out of Git after preserving required install links. |
| F9 | P2, READ: `lib/ui/screens/territory_screen.dart` | Screen starts with an empty list and does not automatically load existing ownership. Sync & refresh is disabled when claiming is off, although viewing should be separate. Add view-only refresh/loading and an account-aware initial fetch without creating publish consent. Empty UI currently does not establish that the account owns nothing. |
| F10 | P2, PARTIAL: migration 019 lines 11,40,163; edge function messages | Default/takeover/blocked names still say “Test territory”; edge errors can surface old test jargon through sync. v0.4.5 removed headings, not every server-originated string. Plan a forward migration and error-copy cleanup with receipt/name regression tests; do not rewrite an already-applied migration and assume production changed. |
| F11 | P2, READ: `lib/services/territory_cache.dart`; map imports/loader | TerritoryCache unit tests pass, but the current immediate map loader no longer uses that cache class. Do not describe those tests as proving map caching. Location-change refresh throttling is not push visibility; stationary users may need Refresh. Add bounded stale-data handling/account-generation regressions. |
| F12 | P2, PARTIAL: `CloudService._http/sync/_backupGpx`; READ: `OutboxWorker.kt` | Dart responses are decoded without a byte bound; sync rereads/reuploads GPX for already-synced walks; native outbox only handles ranked verification, not optional GPX/immediate claims. Account isolation is deliberate, but duplicate sync implementations drift. Add size limits, backup content/updated markers, retry telemetry and a unified explicit contract. |
| F13 | P2, READ: `lib/main.dart`; PARTIAL: `CloudService.initialize` | App startup awaits callback/session initialization before runApp. Slow auth callback work can delay first UI. Add nonblocking startup state and bounded retry without losing callback ownership. |
| F14 | P2, READ: workflow analyzer flags; test preview code | Analysis deliberately does not fail warnings/infos. Screenshot tests render UI but do not compare golden baselines, and the Start map is a coloured placeholder. Record warning debt and distinguish screenshots from real-map/device evidence. |
| F15 | P2, READ: `README.md`, `.gitignore`, docs and release script | README describes ranked rules separately now, but old implementation/setup/progress notes and screenshots remain dated, contradictory evidence if read as current. Git hygiene comment says heavy binaries never enter Git while allowing a tracked 95MB APK. Explicitly mark archival docs, provide current support/privacy contact and reconcile claims before presentation. |

Additional reading findings: `CloudService.exportAccount` exports ranked data but
omits the new immediate-claim membership/tickets/receipts/contributions/ownership
model (F16, P2); extend the owner export RPC and test it. Native H3 license/NOTICE
files are present in source, but no explicit Flutter LicenseRegistry registration
or packaged native notice was found (F17, P2); confirm required notices are available
to APK recipients, not just source readers. Suspending a profile recomputes ranked
ownership; the immediate map does not filter suspended owners, so align this with
moderation semantics too (F18, P1; migration 005 vs 019).

## Element-by-element architecture/behavior assessment

| Element | Evidence | Assessment / limit |
|---|---|---|
| Flutter shell, appearance, onboarding | READ + widget CI | Clear Start/League/Me; private guest walks; themes/reduced-motion and 48dp controls. Actual TalkBack, sunlight contrast, large-text on all dialogs unchecked. |
| Account/auth boundary | READ security/Google tests, PARTIAL cloud/MainActivity | Keystore-backed session vault, PKCE, constrained browser destination, callback path/port checks, expired/implicit callback rejection and account guards. No private service key in client configuration. Real email delivery/recovery/linking and malicious response/race matrix remain unchecked. No new cryptographic design or analysis performed. |
| Native recorder | READ | Explicit session start, pause/resume segments, step corroboration and foreground notification, durable checkpoints; completed/old data not reassigned to a new account. OEM/process/storage behavior still unproven. |
| GPS policy | RUN host/CI policy tests + READ | Freshness, noise floor, steps/displacement and conservative no-hardware fallback. Distance is intentionally not inferred from steps or a stationary timer. Conservative gating can undercount; no accuracy claim from unit tests. Mock flag preserved for server rejection, not proof of attested hardware. |
| Current hex | RUN canonical fixtures + READ H3 bridge | Genuine local res9 polygon independent of auth/server/claim switch. Closed GeoJSON ring, valid coordinate rejection, neutral ownership. JNI packaging now explicitly checked in APK CI. Antimeridian/pentagon/boundary fuzzing and Mapbox device rendering unchecked. |
| Basemap/offline map | READ map/source | Basemap needs Mapbox network/cache; no bundled offline district map. Local H3 geometry alone does not guarantee a visible basemap. Full Abbottabad district safe-area dataset is not supplied. |
| Local persistence/GPX | RUN SQLite migration check; READ Room/writer/privacy | v1→v5 additive SQL preserves sample records and marks legacy evidence untrusted. Atomic original GPX writes, private paths, escaped XML serialization, trimmed share copies. Real Room schema validation, low-storage, interruption and shared URI revocation matrix unchecked. |
| Offline sync | READ native + PARTIAL Dart | Room remains local source/outbox; network-constrained retries and owner binding. Offline-started fitness is retained but cannot retroactively obtain a competitive ticket. Claims/route backup require foreground stages; no blanket “fully offline gameplay” claim. |
| Ranked referee | READ 001/015 portions + RUN isolated full backend CI | Client summaries never directly award score; server tickets, evidence validation, caps, replay/concurrency, season/day rules and delayed snapshots. Global advisory lock is a throughput bottleneck; tests are not production load/attestation proof. |
| Immediate claims | READ edge/019 portions + RUN SQL regressions | Separate server-owned tables, canonical geometry, verification, customize and read isolation; no League credit. Admission/privacy differences listed above; SQL fixtures do not prove a two-phone walk. |
| Live Supabase metadata | RUN read-only connector queries | Project healthy, 22/22 public ordinary tables have RLS; function ACL/search_path inventory inspected, core internal mutation functions restricted; zero enabled reviewed ranked cells; decay/ticket-retention cron active. All 13 public RLS policies also inspected: private rows constrained to auth.uid; ruleset read is intentionally public-to-authenticated. RLS flags alone are not a policy proof; full production role/JWT/network matrix not run. |
| Deployment parity | RUN migration/function metadata | Live migration history uses different timestamps and extra correction migrations compared to repository filenames. Deployed edge v1 performs its own bearer lookup even though gateway verify_jwt=false; not an unauthenticated-write proof. Source formatting differs. All deployed function bodies/schema definitions were not byte-for-byte compared. |
| Dependencies/native H3 | RUN compile/fixtures, npm audit; inventory | H3 4.2.1 source/license retained and matches server library version. Transitive Flutter/Gradle vulnerability/license inventory, vendored core line-by-line algorithm review and specialist history secret scanning remain unchecked. |
| Release/update chain | READ + CI/asset verification below | Fixed repo, HTTPS destination policy, stable-tag/metadata checks, bounded download, checksum/package/version/same-cert validation, private FileProvider and explicit installer handoff. No silent install or forced updates; stable signing still essential. |
| Docs/history/PR presentation | RUN git/gh inventory + READ current docs | Main and released branch differ substantially; historical open PR #1 should be triaged by owner, not auto-merged. Every historical diff/PR discussion/tag/binary has not been semantically re-reviewed. |

## Updater: existing flow, gaps fixed, and exact proof boundary

Existing v0.4.5 code already checked Latest via native HTTP, compared installed
versionCode, throttled launch checks to six hours, offered manual Settings checks,
downloaded an ARM64 APK and delegated installation to Android after validation.
It was **not missing** and was not duplicated.

This follow-up (target **0.4.6+46**) adds:

1. Cancellable version/release-notes review before download; notes are bounded plain
   text, never executable Markdown/HTML. Separate installer approval remains.
2. Exact reviewed release passed to native preparation; reject/recheck if Latest
   changes. APK versionName and versionCode must match that reviewed metadata.
3. Cache version recorded with checksum; repeat validation before install. Older
   caches lacking version metadata redownload safely. Native operations serialized.
4. Policy tests for build bounds/tag mismatch, throttle/manual/clock behavior and
   exact artifact matching; UI/service tests for review decline, errors, explicit
   actions, active-walk suppression and nonblocking offline launch.
5. SDK apksigner verification, aapt identity/version comparison, packaged ARM64 H3
   check and public certificate fingerprint in CI build-info. Release publication
   refuses replacing an existing version from another source.
6. Cleaner update screen copy, current README/acceptance instructions and removal
   of obsolete supervisor wording from the release-note generator.

The APK channel is fixed to this repository; no walk/account/location payload is
sent to GitHub. GitHub still receives normal IP/User-Agent traffic. Metadata and
checksum from one release are not an independent trust root; installed certificate
matching and Android package verification remain essential. Missing permissions
open Android Settings; returning requires an explicit installer retry. Opening the
installer is **not** reported as successful installation. Offline/rate-limit/server
errors preserve current app/walks. Active recording/paused/saving blocks preparation
and installer opening, including a native recheck immediately before handoff.

## Verified by running in this task

- `git status/fetch/log/diff`, `gh release list/view`, PR list and release asset
  metadata established the baseline above; no merge/close or production reset.
- `python3 scripts/test_local_hex.py`: passed canonical IDs for Abbottabad,
  London and Santiago, closed rings/coordinate bounds/unowned properties, invalid
  inputs rejected. This compiles shipped C/C++ helper, not Android JNI runtime.
- `python3 scripts/test_local_migrations.py`: passed sample SQLite preservation;
  explicitly not an Android Room migration instrumentation test.
- `python3 scripts/check_milestone_scope.py`: passed structural guardrails.
- `npm ci --prefix tools/pilot-cells --ignore-scripts --no-audit --no-fund` and
  `npm test --prefix tools/pilot-cells`: **4/4 passed**. `npm audit --omit=dev`:
  **0 reported vulnerabilities** in that tool's installed dependency graph only.
- `sha256sum -c releases/SHA256SUMS`: passed released v0.4.5 artifact.
- Vendored H3 comparison: all include/core files and LICENSE/NOTICE/VERSION
  byte-identical to canonical upstream v4.2.1. This is provenance, not a fresh
  algorithm/security review.
- `python3 scripts/test_apk_metadata.py`: passed legacy, SDK-range and actual
  observed `V2 Signer:` label fixtures; rejects public-key/source-stamp digests,
  multiple distinct certificates and wrong APK version. This tests parsing, not
  certificate authenticity; SDK apksigner does that separately in CI.
- `bash -n scripts/publish_apk_release.sh` and `git diff --check`: passed.
- Narrow full-history pattern scan: 267 UTF-8 text blobs scanned, 18 binary and
  6 >2MB blobs excluded; zero matching private-key/GitHub-token/Supabase-secret
  patterns. This is not a full entropy/specialist secret scan or proof of absence.
- Live read-only Supabase metadata queries: results above. No auth config/secrets,
  private routes or account data fetched; no production migrations/data changes.
- Backend workflow **52555537933**, source `0895f5f`: **SUCCESS**. Ordered migration
  chain, every SQL regression file and Python concurrency driver actually run in
  isolated PostGIS CI (not the live project). Backend source unchanged afterward.
- First Android run **52555473591** failed three updater tests because an
  indeterminate progress animation remained underneath the review dialog; fixed.
  Second **52555819961** failed a test's exact-type finder for icon-style buttons;
  replaced by an actual retry action assertion. These failures are retained as
  evidence, not called passes. Intermediate **52556087087** was canceled by a newer
  commit. Run **52556175758** passed analysis, widgets, ARM64 build and native
  tests but failed the newly added APK verification step; publication was correctly
  blocked. Added explicit failure annotations to diagnose the precise SDK check.
  Runs **52557424129** and **52559025777** localized that parser failure: this
  SDK reports `V2 Signer: certificate SHA-256 digest`, not just `Signer #1`.
  Added that exact observed label to parsing/regressions without accepting
  public-key or source-stamp digests. No failing candidate was published.
  Final Android result is recorded in the validation addendum below.

Local Flutter/Dart/Java/Kotlin/Android SDK/Postgres/Docker executables are absent.
Mobile analysis/widgets/build/native tests run in GitHub CI, not this local shell.

## Unchecked acceptance matrix (must not be silently signed off)

| Area | Required check / reason not run |
|---|---|
| Same-key update | Install stable baseline then higher signed build, preserve Room/GPX/login; no connected Android device/emulator or configured stable signer |
| Installer paths | Android 8/current permission grant/deny, return, cancel, no installer, rotation/process kill; no device |
| Native updater failures | Real redirects, truncated/slow/offline download, bad checksum/package/version/cert, low storage and concurrent lifecycle; UI mocks/pure policy tests are not native HTTP/PackageManager integration |
| Recording | Physical step sensor/GPS, screen-off/battery saver, permission revoke, poor GPS, finish/process death/disk-full; host fixtures cannot establish device behavior |
| Territory | Both phones, private zones/blocks/takeover/names/colours/current polygon at boundaries; no phones/real walks |
| Auth | Email/Google recovery/link, session rotation/replay races and SMTP operational delivery; no live account manipulation in this audit |
| Security/supply chain | High-coverage specialist secret scan, Flutter/Gradle advisory/SBOM, transitive license inventory and external assessment; local regex scanning is narrow, npm audit is limited |
| Database parity/load | Full definition parity, production gateway limits, query plans/load, log retention/backup restoration; metadata checks only, no production load/destructive actions authorized |
| Exhaustive review | Remaining per-file semantic coverage and every historical PR/commit/body; exact outstanding paths recorded rather than falsely claiming completion |

## Prioritized execution plan

1. Keep the PR unmerged until final Android checks and the remaining review scope
   are reported. Do not call the end-to-end updater proven solely from code/CI.
2. Configure stable signing; perform same-key device upgrade with confirmed backups.
3. Reconcile immediate-claim admission, publish/withdraw consent and privacy copy
   with ranked adult rules; forward-only migrations and regression tests.
4. Add native HTTP/installer and Room/service lifecycle integration tests; complete
   physical GPS/two-phone acceptance. Keep test fixtures isolated.
5. Fix stale async UI responses and account save/delete guards; bound edge/client
   streams, apply quotas, reduce duplicate GPX upload, define retention.
6. Lock mobile dependencies/action revisions, inventory advisories/licenses and
   complete semantic/history review register. Archive stale docs and streamline
   demonstration materials with a real support/privacy contact.

## Final validation addendum

**Android 52560540175, retry attempt 2: SUCCESS**, source
`5db6494c2060c48069b2e9befc02981ed2b1fd26`, publication commit `0ab98b0`.
Attempt 1 failed to resolve known Maven dependencies `asm:9.1` and
`javawriter:2.5.0`; retrying the same source without dependency/toolchain changes
passed. The new SDK verification stage passed, alongside analysis, all Flutter
tests, native unit tests, ARM64 compilation, preview generation and publication.
The earlier SDK parser failures were tooling defects and remained fail-closed;
no failing candidate replaced Latest.

Latest is now **v0.4.6+46**, with APK/checksum/build-info assets. Local published
APK checksum verified:
`27963ea26c168ef174fad4b2714c0be690c21a6d6a7ccaa847dc5bc55cb5e1b3`.
APK is 95,557,313 bytes; SDK checked package `com.terrastep.fyp`, native
versionName `0.4.6`, versionCode `46`, and packaged ARM64 H3 shared library.
Build-info records SDK-verified certificate fingerprint
`6fa4bac4bf2587842afbde6ded2ff7d873603a06fa313bb3ff92b0ce5f8923f7`.
The failed prior runner reported a different certificate (`cf69774a…`), reinforcing
why temporary signing is not key continuity. This APK remains explicitly labeled
**temporary-debug-key**. A successful on-phone same-key update is still unchecked.

The public release body now reflects local H3 and reviewed updates, without the
obsolete “Supervisor test mode” entry. Screenshots `app-updates.png` and
`settings.png` were rendered by Flutter CI, not screenshots of a real phone
installer/download. Main is unchanged; draft PR **#7** is open and unmerged.
All remaining semantic-review limits in this document still apply; a green build
does not complete the exhaustive audit requested by the owner.
