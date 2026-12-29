# Terrastep

A private Android walking companion with a server-authoritative, adult-only local territory pilot. **Start · League · Me. No Marketplace.**

## App
- Deep-green frosted/glass surfaces, light/dark/system themes, scroll-safe layouts and reduced-motion handling.
- Native Kotlin foreground recorder: explicit start, pause, resume and finish; notification finish action; step corroboration, GPS filtering, durable Room checkpoints and interrupted-walk recovery.
- Local originals and GPX inspection, sharing and Downloads export.
- Email accounts, confirmation/recovery links back into Android, secure Keystore-backed token storage, private cloud summaries, account-bound retries, export and account deletion.
- Separate adult competition opt-in; exclusion circles; player reports, block/unblock; local-data deletion, diagnostics and safety help.
- Personal goals, initials/avatar palette, observed moving time and optional estimated active calories. Estimates require the optional 19–59 age-band model and weight snapshot; they never buy competitive credit.
- Private permanent achievement records; weekly league, independent 28-day seasons, previous-season board, personal territory names/colors.

## Territory and updates

The current-location resolution-9 H3 polygon is calculated locally on Android;
viewing it needs a valid GPS fix and map visibility, not sign-in or claim opt-in.
Mapbox basemaps still require network/cache availability. Displaying a cell never
awards it. **Claim territory** is a separate signed-in option with online start
tickets and server verification; nearby claims currently use the separate
immediate-publication pilot tables, not the ranked League rules below. Those
claims are visible to nearby participating accounts; they are not a private group.
The ranked safe-area gate remains closed until reviewed cells are enabled.

Me → Settings → **App updates** provides a manual check. Launch checks are
throttled to six hours; downloads and Android installation always need consent.
See [update/signing limits](docs/APP_UPDATES.md) and the
[current critic review](docs/CRITIC_REVIEW.md). Temporary signing still blocks
reliable in-place upgrades; never uninstall the only copy of local walks.

## Ranked referee (separate from immediate pilot claims)
Postgres—not Flutter—assigns reviewed H3 polygons, validates timestamp/elapsed-time/step/accuracy/mock evidence, serializes award transactions and applies idempotent receipts. Rules v1: 1 point/eligible minute, 6 points/cell/day, 45/person/day, 7-day linear decay, 2-point neutral capture, incumbent release below 1, takeover margin `max(2, 20%)`. Pilot calendar: Asia/Karachi. Offline ranked upload grace: 24 hours after finish, bounded by a server-issued start ticket and season finalization.

Public ownership and territory styling use snapshots delayed **at least 30 minutes**. Exact routes/live opponent locations are never exposed by the public read RPCs. Raw evidence is not persisted in application tables. Infrastructure log retention is a separate Supabase operator responsibility.

## Install / run
**[Download latest Android APK](https://github.com/Nemat-commits/FYP/releases/latest/download/terrastep-latest-arm64.apk)** · [Latest release details](https://github.com/Nemat-commits/FYP/releases/latest)

**Android validation for the current APK:** see its exact source commit and successful validation run in the [Latest release notes](https://github.com/Nemat-commits/FYP/releases/latest) and attached `build-info.json`.

The current evaluation APK is in [`releases/`](releases/README.md). Its historical filename is retained to avoid duplicate large binaries. Check `build-info.json`, `SHA256SUMS` and the linked successful workflow before distributing it; the GitHub **Latest release** is refreshed automatically after successful Android builds. Older releases remain historical.

Pinned toolchain: Flutter **3.27.4**, Java **17**, AGP 8.5.2/Kotlin 1.9.22/Gradle 8.7, Mapbox **2.8.0**, compile SDK 35, ARM64/min SDK 26. Do not upgrade the toolchain to work around an unrelated local Flutter selection.

```sh
flutter pub get
flutter analyze --no-fatal-infos --no-fatal-warnings
flutter test
flutter run --dart-define=MAPBOX_ACCESS_TOKEN=YOUR_PUBLIC_MAPBOX_TOKEN
```

Android Studio: choose `lib/main.dart`, the phone target and that same **named** dart-define in Additional run args. Keep local run configurations/token files unshared. The repository's Mapbox Actions secret is injected by CI. Never ship a Mapbox secret/download token.

The Terrasetp URL and **publishable** Supabase key are configured in `CloudService`. They are public client configuration; private tables are protected by RLS. No service-role key is in app source. Optional build overrides: `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY`. No Vercel or Drive runtime dependency is required.

## Important activation gates
**This is an evaluation/pilot build, not a certified commercial release.**
1. Ranked cells remain empty/closed until a human organizer reviews safe public walking areas. Candidate H3 generation never enables them automatically.
2. Supabase's project currently has no custom SMTP provider configured. Confirm email delivery for the intended pilot addresses; configure a provider for general users. Do not disable email verification to conceal delivery problems.
3. Validate the final APK on the real phone: email links, permissions, paused/finished sensor shutdown, screen-off walking, process interruption, offline reconnect, export/share and large text. CI cannot prove GPS accuracy, battery life or OEM behavior.
4. Provide a real pilot support/privacy contact and review the privacy notice and store disclosures before inviting external users. There is no claim of perfect anti-cheat or production-scale hardening.

See [implementation/verification status](docs/FULL_PRODUCT_PROGRESS.md), [operator runbook](docs/PILOT_OPERATIONS.md) and [historical milestone architecture](docs/TERRASTEP_IMPLEMENTATION.md). The Product and Technical Plan is the specification; its P1/P2 future features are not commercial-release claims.

## Backend setup and second review
See [Supabase setup, owner-guided Google configuration and second-pass test results](docs/SUPABASE_SETUP_AND_SECOND_REVIEW.md). Google sign-in is owner-confirmed working; explicit account-linking, SMTP delivery and the remaining field/security/UX checks are tracked separately.
