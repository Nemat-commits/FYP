# In-app Android updates

## What the app does

- A non-blocking launch check, at most once every six hours, reads the fixed repository's latest stable GitHub release and `build-info.json`. Offline errors/rate limits never prevent walking. Settings > App updates provides an explicit manual check at any time.
- Checks do not contact Supabase or send walk/account/location data. GitHub receives normal network metadata such as IP and User-Agent. They do not download APKs automatically.
- The user chooses **Download & verify APK**. The user then separately chooses **Open Android installer**. Android may first require “Allow from this source”; return to the app and press Open Android installer again. Android's final installation confirmation remains mandatory. This is not silent installation.
- Native code uses fixed GitHub release paths, restricted HTTPS redirects, bounded download size/time and private cache storage. It checks SHA-256 against the release checksum and validates package ID, strictly greater build number and **matching APK signing certificate** before allowing installer handoff. It rechecks before installation. Downloaded checksums alone are not an independent trust root; package certificate matching is essential.
- Recording/paused/saving walks block download and install operations. A downloaded APK is never installed behind the user's back. Android owns installer success/cancellation; opening the installer is not reported as successful installation.
- This is a sideloaded pilot updater using REQUEST_INSTALL_PACKAGES. Play Store distribution needs a separately reviewed store-compliant update/signing setup.

## One-time signing blocker

Historical CI APKs were signed with ephemeral runner debug keys. They cannot be reliably updated in place by a newly signed APK. Do not uninstall the only copy of local walks to resolve this. Export originals and verify cloud GPX backups first.

GitHub Actions secrets management is forbidden to this session's integration (HTTP 403). No key was generated, uploaded or committed by the agent. The organiser must configure a stable private key once. Workflow support is implemented, but **until these secrets are present the build remains temporary-debug-signed and seamless in-place updating is not guaranteed**:

- TERRASTEP_ANDROID_KEYSTORE_BASE64
- TERRASTEP_ANDROID_KEYSTORE_PASSWORD
- TERRASTEP_ANDROID_KEY_ALIAS

The build fails if a supplied key is incomplete/invalid instead of silently falling back. With no key supplied it emits a clear warning and labels build-info `temporary-debug-key`; with a supplied key it labels it `stable-pilot-key`. Keep the exact same key and alias for subsequent releases. Never publish a keystore as a release artifact.

### Organiser: Windows PowerShell

Requires Java 17 (JAVA_HOME or keytool on PATH), GitHub CLI (`gh`) and repository administration rights. Run `gh auth login` locally if necessary. Download/clone the current source, open PowerShell in that folder and paste:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File ".\scripts\setup-android-signing.ps1"
```

The script creates/reuses `$HOME\Terrastep Signing Backup\terrastep-pilot.jks`, prompts locally for the password and uploads the three values directly to encrypted Actions secrets using your local GitHub session. It never asks for credentials in chat. Press Enter at keytool's key-password prompt so it matches the store password. Keep an encrypted/offline backup of that file and the password; do not regenerate it every build. Do not run the script against an existing differently named key without adapting the alias first.

Then rebuild the latest branch from GitHub Actions. A first transition from an old debug key to this stable key will generally require a manual replacement after confirming backups. After installing that stable-key baseline, later higher-version stable-key builds can update in place and Android normally retains app data. This still needs actual update/device acceptance; never promise data retention after uninstall.

## Versioning/release discipline

Bump Flutter version **and build code** for every distributed update. Android version values derive from Flutter metadata. The updater compares the `+build` value to the installed native versionCode, not a release title/date. Equal/lower builds are not offered. Publish APK/checksum/metadata together through the validated build workflow. Mutable release asset races are caught by checksum or native version/signature checks; retry after publication completes.

## Acceptance not yet claimed

Real network downloads on slow/interrupted connections, redirect behavior on phones, Android 8 and newer unknown-source settings, installer cancellation, low storage, process recreation, signature mismatch and a successful same-key update preserving Room/GPX need device/emulator acceptance. Unit/widget tests do not prove these. Automatic check is on app launch, not background polling while the app is closed.

## Build evidence

v0.4.4+44, source **8279736e81914c91c7530d4af6193bf48a86c6df**, CI **50444501084**: Dart analysis, widget tests (separate check/download/install actions, signature-error state), native update-policy/GPS tests, ARM64 release compilation and Latest release publication passed. APK checksum verified locally. Screenshot `docs/screenshots/app-updates.png` is Flutter-rendered, not a live download/installer screenshot. Current build metadata explicitly says **temporary-debug-key**: the organiser signing setup has not been performed. Script uses redirected stdin without an added newline when setting secrets; no key/password was uploaded by this session. Windows script execution and actual Android update acceptance remain unverified.

## 0.4.6+46 review improvements

The existing updater is retained, not duplicated. Download now opens a cancellable
version/release-notes review dialog. Notes are untrusted plain text, limited to
12,000 characters; no HTML, script or URL is executed. Automatic launch notices
remain unobtrusive. Manual checking is available from Me → Settings → App updates.

The reviewed `latestVersion` is passed to native preparation. If Latest changes,
the user must recheck instead of silently receiving a different version. Native
validation now requires APK versionName **and exact versionCode** to match the
reviewed metadata, in addition to package, checksum, newer-build and same-signer
checks. Cached downloads persist their version alongside the checksum and are
revalidated before opening the installer. Old cached entries lacking a version
are downloaded again. Native operations are serialized across screens.

CI now runs Android SDK `apksigner verify`, compares `aapt` package/version data to
pubspec, checks that the ARM64 H3 library is actually packaged, and records the
public signing certificate fingerprint in build-info.json. This fingerprint is
provenance, not a substitute for Android's package verification. Publication
refuses to replace an existing version from a different source commit.

New policy tests cover metadata/version mismatch, Android build bounds, manual
throttle bypass, six-hour boundary and clock rollback. Flutter tests cover review
cancellation, offline/manual retry, explicit permission handoff and automatic
active-walk suppression. They mock the platform channel: they do **not** establish
successful phone installation or exercise native HTTP/PackageManager end-to-end.
Stable signing and the physical acceptance matrix above remain required.


### 0.4.6 validation result

Source `5db6494c2060c48069b2e9befc02981ed2b1fd26`, Android run
[52560540175](https://github.com/Nemat-commits/FYP/actions/runs/52560540175)
(retry attempt 2) passed analysis, widgets/service tests, native tests, ARM64 build,
SDK signature/package/version/H3 packaging checks and release publication. Local
release checksum verified. The first attempt hit transient Maven resolution
failures; no toolchain/dependency pins were changed for the successful retry.
The SDK's `V2 Signer:` report format has a parser regression fixture.

Latest v0.4.6 assets contain APK, checksum and build-info including the public
signing-certificate fingerprint. Signing still says `temporary-debug-key`. This
validates build/publication and policy/UI paths, **not** native network downloads
on a phone or successful Android replacement preserving data. See the current
critic review and per-file coverage register for remaining gaps.
