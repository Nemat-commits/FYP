"""Exercise report parsing with isolated APK fixtures, never real user data."""
from pathlib import Path
import os
import subprocess
import tempfile
import zipfile

script = Path(__file__).with_name('verify_apk_metadata.py').resolve()
sha = 'a' * 64
with tempfile.TemporaryDirectory(prefix='terrastep-apk-metadata-') as directory:
    root = Path(directory)
    (root / 'pubspec.yaml').write_text('version: 0.4.6+46\n')
    apk = root / 'build/app/outputs/flutter-apk/app-release.apk'
    apk.parent.mkdir(parents=True)
    with zipfile.ZipFile(apk, 'w') as z:
        z.writestr('lib/arm64-v8a/libterrastep_hex.so', b'fixture-not-native-code')
    (root / 'apk-badging.txt').write_text("package: name='com.terrastep.fyp' versionCode='46' versionName='0.4.6'\n")
    cases = [
        (f'Signer #1 certificate SHA-256 digest: {sha}\n', True),
        (f'V2 Signer: certificate SHA-256 digest: {sha}\n', True),
        (f'V2 Signer: certificate SHA-256 digest: {sha}\nV3.1 Signer: certificate SHA-256 digest: {sha}\n', True),
        (f'V2 Signer: public key SHA-256 digest: {sha}\n', False),
        (f'Signer (minSdkVersion=26, maxSdkVersion=32) certificate SHA-256 digest: {sha}\n'
         f'Signer (minSdkVersion=33, maxSdkVersion=2147483647) certificate SHA-256 digest: {sha}\n', True),
        (f'Signer #1 public key SHA-256 digest: {sha}\n', False),
        (f'Source Stamp Signer certificate SHA-256 digest: {sha}\n', False),
        (f'Signer #1 certificate SHA-256 digest: {sha}\nSigner #2 certificate SHA-256 digest: {"b" * 64}\n', False),
    ]
    for text, accepted in cases:
        (root / 'apk-signing.txt').write_text(text)
        result = subprocess.run(['python3', str(script)], cwd=root, env={**os.environ, 'RUNNER_TEMP': str(root)}, capture_output=True)
        assert (result.returncode == 0) == accepted, result.stderr.decode()
    (root / 'apk-signing.txt').write_text(f'Signer #1 certificate SHA-256 digest: {sha}\n')
    (root / 'apk-badging.txt').write_text("package: name='com.terrastep.fyp' versionCode='45' versionName='0.4.6'\n")
    assert subprocess.run(['python3', str(script)], cwd=root, env={**os.environ, 'RUNNER_TEMP': str(root)}, capture_output=True).returncode != 0
print('APK metadata report tests passed: legacy/ranged duplicate identity, wrong version, ambiguous signer, public-key/stamp rejection.')
