# Terrastep Android pilot — v0.4.0+40

`terrastep-milestone30-arm64.apk` is the **historically named output path**, now used for the upgraded pilot. It is not an assertion that the APK still has the old milestone scope. The current app has Start / League / Me and no Marketplace.

After a successful build, `build-info.json` records the source commit and validation run that produced this file. Until that job finishes, an existing APK can still be an earlier build. Always check metadata and checksum together.

```sh
sha256sum -c releases/SHA256SUMS
```

ARM64, Android 8.0/API 26 or newer. Evaluation release-mode APK, **debug-signed**, not a production Play Store release. A CI runner's debug signing key can differ from your installed build. **Export important GPX first before any uninstall.** Rebuilding through your existing Android Studio setup preserves its local signing key. Room migrations preserve old records when updating with compatible signing; reinstalling does not.

Accounts and private backup are configured for Terrasetp. Ranked play is intentionally closed until the organizer installs reviewed safe cells. No demo walks or fabricated winners are included.

**[Download the latest APK](https://github.com/Nemat-commits/FYP/releases/latest/download/terrastep-latest-arm64.apk)** from the front-page [Latest release](https://github.com/Nemat-commits/FYP/releases/latest). Successful Android builds update this release automatically, together with its checksum and build metadata. Failed or superseded builds do not replace it. The v0.3.3 release remains historical. See `docs/PILOT_OPERATIONS.md` for activation and physical-device checks.
