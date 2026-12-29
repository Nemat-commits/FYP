"""Check SDK-verified APK reports against Flutter metadata before publication.
Run only after apksigner verify and aapt dump badging have succeeded in CI.
"""
import os
from pathlib import Path
import re
import zipfile

temporary = Path(os.environ['RUNNER_TEMP'])
version = next(line.split(':', 1)[1].strip() for line in Path('pubspec.yaml').read_text().splitlines() if line.startswith('version:'))
name, code = version.split('+')
report = (temporary / 'apk-badging.txt').read_text()
match = re.search(r"package: name='([^']+)' versionCode='([0-9]+)' versionName='([^']+)'", report)
assert match and match.groups() == ('com.terrastep.fyp', code, name), 'APK identity/version differs from source'
with zipfile.ZipFile('build/app/outputs/flutter-apk/app-release.apk') as apk:
    assert 'lib/arm64-v8a/libterrastep_hex.so' in apk.namelist(), 'Native H3 library missing from APK'
signing = (temporary / 'apk-signing.txt').read_text()
# SDK versions may print the same certificate once per supported SDK range.
# Deduplicate certificate identities, never public-key or source-stamp digests.
signers = {value.lower() for value in re.findall(r'^(?:Signer|V[1-4](?:\.\d+)? Signer)[^\r\n]* certificate SHA-256 digest:\s*([0-9a-fA-F]{64})\s*$', signing, re.M)}
assert len(signers) == 1, 'Expected one unique SDK-verified APK signing certificate'
(temporary / 'apk-signer-sha256.txt').write_text(next(iter(signers))+'\n')
print('Verified APK package/version, ARM64 H3 library and one SDK-verified signing certificate.')
