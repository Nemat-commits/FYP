#!/usr/bin/env bash
# Run only after the Android build and tests pass. Never publishes a failed build.
set -euo pipefail
cd "$(dirname "$0")/.."
sha256sum -c releases/SHA256SUMS
repo="Nemat-commits/FYP"
version=$(python3 -c 'import json; print(json.load(open("releases/build-info.json"))["version"].split("+")[0])')
source=$(python3 -c 'import json; print(json.load(open("releases/build-info.json"))["source_commit"])')
run=$(python3 -c 'import json; print(json.load(open("releases/build-info.json"))["validation_run"])')
tag="v$version"
staging=$(mktemp -d)
trap 'rm -rf "$staging"' EXIT
cp releases/terrastep-milestone30-arm64.apk "$staging/terrastep-latest-arm64.apk"
cp "$staging/terrastep-latest-arm64.apk" "$staging/terrastep-v${version}-arm64.apk"
cp releases/build-info.json "$staging/build-info.json"
(cd "$staging" && sha256sum terrastep-latest-arm64.apk "terrastep-v${version}-arm64.apk" > SHA256SUMS)
cat > "$staging/notes.md" <<EOF
## Terrastep $version — latest validated Android pilot

Download **terrastep-v${version}-arm64.apk** below (the latest-named asset is an identical copy). ARM64 · Android 8.0/API 26+.

Permanent latest APK link: https://github.com/$repo/releases/latest/download/terrastep-latest-arm64.apk

- Start / League / Me; no Marketplace.
- Account-isolated walks, email/Google accounts, privacy-trimmed GPX sharing.
- Durable offline backup, adaptive tracking, privacy exclusions and league corrections.
- Responsive walking dashboard, immediate territory controls, GPS-independent tilt and fewer redundant map updates.
- Start no longer waits for the server ticket; removed the Start note and Finish pop-ups.

**APK source:** $source
**Android validation:** https://github.com/$repo/actions/runs/$run
The attached build-info.json and SHA256SUMS identify the actual APK; release assets are refreshed after successful builds of this version. The version tag identifies the initial release, not necessarily the most recent asset source.

Evaluation APK is debug-signed, not a production/store release. Export important GPX before any uninstall if Android reports a signature mismatch; uninstalling deletes local data. Physical accuracy, battery and lifecycle acceptance are not claimed. Ranked activation still requires reviewed safe pilot cells; SMTP recovery delivery and production hardening remain open.
EOF
# Upload first, then promote, so a new release is not Latest without its APK.
if ! gh release view "$tag" --repo "$repo" >/dev/null 2>&1; then
  gh release create "$tag" --repo "$repo" --target "$source" --draft --title "Terrastep v$version — Android pilot" --notes-file "$staging/notes.md"
fi
gh release upload "$tag" --repo "$repo" "$staging/terrastep-latest-arm64.apk" "$staging/terrastep-v${version}-arm64.apk" "$staging/SHA256SUMS" "$staging/build-info.json" --clobber
gh release edit "$tag" --repo "$repo" --draft=false --latest --title "Terrastep v$version — Android pilot" --notes-file "$staging/notes.md"
