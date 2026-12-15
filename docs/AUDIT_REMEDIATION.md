# Audit remediation and evidence — 14 November 2026

This is an implementation/evidence ledger, not pilot acceptance or a store-readiness certificate. The supplied audit evaluated an older revision; findings were checked against current code rather than adopted verbatim. Marketplace remains excluded. No simulated walks or reviewed-cell activation were introduced.

## Implemented

- **Account isolation:** owner-scoped native listing, detail, regeneration, export and deletion; guest is an owner scope, not a wildcard. Active recording/paused/saving prevents account switching. Recovery now checks before contacting Auth, as well as native session-write protection.
- **Auth:** initiated email/Google PKCE, encrypted verifier and pending owner/purpose/expiry, serialized callbacks, strict callback/browser destination validation; implicit fragment tokens rejected. Same-owner Google linking retained. This does not make a custom URI scheme a verified Android App Link.
- **GPX:** Android document picker for API 26+, persisted regenerated paths, atomic writes, owner directories, privacy-trimmed sharing with segment breaks and no exact-time metadata/endpoint waypoints, full-original warnings and export tests. Longer sanitized session IDs avoid eight-character export collisions. External recipients retain their own copies.
- **Recorder:** one-second timer separated from ten-second persistence/five-second notification cadence; immutable route snapshots and version-based updates; finish confirmation/summary, permission context and lifecycle-aware map. Idle telemetry clears the displayed route. Hardware-corroborated stationary GPS backoff added (5s moving, 30s stationary), without an accuracy or battery claim.
- **Offline backup:** network-constrained WorkManager reads owner-bound completed Room records after notification Finish/recovery and after sign-in. Uses the current encrypted access token, not competing refresh-token rotation. Expired credentials wait for foreground reauthentication/refresh. Server remains authoritative; duplicate activity insert and referee replay are safe.
- **Backend:** validate admission/shape before fail-fast global lock; malformed evidence produces terminal receipts; overlap/active-time bounds; full-cell privacy-zone intersections and retroactive purge; blocked identities neutralized without removing cell polygons. Migration 017 replaces the ownership function explicitly and evaluates closed seasons at their exact grace boundary even when cron runs late; a rollback regression covers late finalization and replay. Live deployment of 017 is tracked separately from 015/016.
- **League:** geodesic area, active-day tie-break, separate metric/season choices, published cutoff and date metadata, previous-season weekly semantics.
- **UI:** map-based exclusion picker with optional coordinates, scoped deletion copy, skippable onboarding, all-time activity, measured active time, theme/avatar labels, about/licenses, account/backup hierarchy, opt-in glass blur. Empty names and grapheme initials are safe; live metric icons and finish-summary keys corrected.
- **Automation:** ordered migration replay, SQL negative/privacy/security tests and actual independent-connection concurrency/replay tests; native GPX/auth/cadence unit tests; auth/onboarding widgets. Android publication checks the branch source before publishing, and superseded builds are cancelled.

## Evidence

- Backend run **48920758741**: passed ordered migrations, SQL suites and concurrent referee/replay test.
- Backend run **48921155955** (b097da7): passed, including league metadata regression.
- Android run **48920672853**: Dart analysis, widget tests, ARM64 release compilation and native GPS/GPX/auth tests passed. Its overall failure was the final branch-publication step, **not** compilation. This run predates native outbox and adaptive cadence changes.
- Live privacy migration 015 and corrected league read model deployed; rollback-only privacy/league checks passed. Test fixtures were not retained. Live migration history contains two named league changes corresponding to corrected repository 016: reconcile history before a future CLI db push, never reset.
- Final Android run **48921568507**, source **4cb3919f5fdf0e51911c6b3d27d109eb77d1b54f**: **PASS** Dart analysis, widget tests, ARM64 release compilation, native tests and APK publication. Backend run **48921568628** for the same source: **PASS** complete ordered migrations, SQL suites (including exact season finalization) and concurrent referee/replay.
- Migration 017 (`exact_season_finalization`) deployed live after CI passed; rollback-only late-finalization/replay test passed. No synthetic records/cells retained.
- Replacement APK published in **0357b3d**; `releases/build-info.json` records its actual source. SHA256 verified locally against `releases/SHA256SUMS`; size **91,563,020 bytes**. This is build/test evidence, not physical acceptance.

## Outstanding acceptance / deliberately not claimed

1. Latest-source APK and native tests passed as recorded above. Notification Finish/offline/reboot/relogin and account isolation need emulator/device lifecycle tests; no physical acceptance evidence exists.
2. Real walking, seated drift, sensorless behavior, battery consumption, OEM process killing, API 26 document picker, font scaling/RTL and accessibility review remain unmeasured. Existing old-APK walks do not validate these fixes.
3. Private Room/GPX originals rely on Android app sandbox/device encryption, not application-layer database encryption. Export cache expiry is startup-based, not guaranteed background deletion. SAF activity-result restoration after process death remains a limitation.
4. Release still needs owner-controlled production signing; no signing credentials were requested or invented. Verified HTTPS App Links require an owner-controlled domain/assetlinks deployment. SMTP verification/recovery delivery remains unresolved. Google login was owner-confirmed, not a substitute for email recovery acceptance.
5. No Play Integrity/device attestation is implemented. Untrusted client GPS/steps cannot prove physical presence. Server rules reduce abuse but do not eliminate synthetic evidence. Global fail-fast locking is retained for correctness; concurrency tests do not establish production throughput or DoS immunity.
6. No reviewed safe pilot cells are enabled. No claim of territorial pilot readiness, store readiness, full localization, or completion of every product-plan setting is made. Weekly walk-day goals, quiet hours, full l10n, application-layer encryption and device attestation are not delivered by this remediation.
7. Historical string-patch migrations are retained for ordered replay compatibility; they were not rewritten destructively. Complete replay is tested in backend CI with minimal auth/cron contracts, not a full provider emulator.

Do not repeat the historical obsolete-data reset. Do not publish a replacement APK based only on Dart parsing or selected tests.


## Walking-screen interaction follow-up

Source `76d7ba19fce8a5398c199be7e7ef798b55f5e56d`, Android CI **49213088845**: analysis, all widget tests, ARM64 compilation, native tests, branch APK publication and Latest release refresh **passed**. APK checksum verified locally after publication.

- Local Start no longer waits for the ranked-ticket network request; native recording response updates the controls immediately. Permission rationale is shown only when recording permissions are missing.
- Tilt changes the current camera viewport without requiring a location fix. Locate has in-flight feedback. Style loading has feedback/retry timeout, and style changes no longer request the same load through both the widget and controller.
- Hex opens a local territory sheet immediately, with visibility control, refresh, guest/no-published-cell/offline states. Territory reads still require the server; map tiles/styles require Mapbox connectivity or cached data. No fake cells were enabled to make the button look functional.
- Map work is serialized/coalesced and unchanged position data is not re-sent on every timer tick.
- New walking dashboard uses responsive metrics/actions, opaque map controls rather than live backdrop blur, selected states, 48dp controls, and 160–220ms interaction transitions that respect reduced motion. Narrow/landscape and large-text dashboard tests pass.
- User-requested removal: no explanatory note under Start, no Finish confirmation or post-save sheet. Finish saves immediately; real errors remain visible. This supersedes the earlier finish-confirmation/summary design entry.
- Actual widget-handler tests cover the hex guest state and direct native Finish call. The platform map itself is replaced only in these widget tests; device Mapbox/GPS interaction and physical accuracy remain unverified.
