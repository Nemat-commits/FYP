from pathlib import Path
import subprocess,hashlib,re
paths=subprocess.check_output(['git','ls-files','-z']).decode().split('\0')
manual=set('''scripts/audit_inventory.py scripts/test_apk_metadata.py docs/CRITIC_REVIEW.md README.md .gitignore pubspec.yaml .github/workflows/build-apk.yml .github/workflows/backend-tests.yml android/app/build.gradle android/build.gradle android/settings.gradle android/gradle.properties android/gradle/wrapper/gradle-wrapper.properties android/app/src/main/AndroidManifest.xml android/app/src/main/res/xml/file_paths.xml lib/main.dart lib/core/app_config.dart lib/core/design.dart lib/ui/first_run_gate.dart lib/ui/home_shell.dart lib/services/update_service.dart lib/services/native_tracker_bridge.dart lib/services/territory_cache.dart lib/ui/screens/app_updates_screen.dart lib/ui/screens/account_screen.dart lib/ui/screens/league_screen.dart lib/ui/screens/private_zone_picker.dart lib/ui/screens/territory_screen.dart lib/ui/screens/user_screen.dart lib/ui/widgets/walk_dashboard.dart android/app/src/main/kotlin/com/terrastep/fyp/geo/LocalHex.kt android/app/src/main/cpp/CMakeLists.txt android/app/src/main/cpp/hex_bridge.cpp android/app/src/main/cpp/hex_geometry.hpp scripts/publish_apk_release.sh scripts/setup-android-signing.ps1 scripts/test_local_migrations.py scripts/test_local_hex.py scripts/verify_apk_metadata.py docs/APP_UPDATES.md docs/SUPERVISOR_DEMONSTRATION.md docs/ACCOUNT_BACKUP_FOLLOWUP.md tools/pilot-cells/generate.mjs tools/pilot-cells/district.mjs tools/pilot-cells/package.json test/app_updates_screen_test.dart test/update_service_test.dart test/ui_preview_test.dart test/territory_screen_test.dart test/territory_cache_test.dart test/live_map_screen_test.dart test/google_auth_test.dart test/walk_dashboard_test.dart supabase/functions/demo-cells/index.ts supabase/migrations/202611140001_reset_foundation.sql supabase/migrations/202611140018_private_gpx_backups.sql supabase/tests/supervisor_demo.sql'''.split())
manual.update(str(p) for folder in ['db','security','updates','sensors'] for p in Path('android/app/src/main/kotlin/com/terrastep/fyp',folder).glob('*.kt'))
manual.update('''android/app/src/main/kotlin/com/terrastep/fyp/service/WalkRecorderService.kt android/app/src/main/kotlin/com/terrastep/fyp/gpx/GpxFileWriter.kt android/app/src/main/kotlin/com/terrastep/fyp/gpx/RoutePrivacy.kt android/app/src/main/kotlin/com/terrastep/fyp/sync/OutboxWorker.kt android/app/src/test/kotlin/com/terrastep/fyp/updates/UpdatePolicyTest.kt'''.split())
partial=set('''lib/services/cloud_service.dart lib/ui/screens/live_map_screen.dart lib/ui/screens/settings_screen.dart android/app/src/main/kotlin/com/terrastep/fyp/MainActivity.kt supabase/migrations/202611140015_privacy_and_referee_review.sql supabase/migrations/202611140019_supervisor_demo.sql'''.split())
rows=[]; signals=[]
for name in paths:
 if not name:continue
 p=Path(name);data=p.read_bytes();sha=hashlib.sha256(data).hexdigest()[:12]
 if name == 'docs/CRITIC_FILE_COVERAGE.md': sha='self: not hashed'
 try:text=data.decode('utf8');binary='\x00' in text
 except UnicodeDecodeError:binary=True;text=''
 # Whole-file pattern pass, not a security certification; never print values.
 if not binary:
  for n,line in enumerate(text.splitlines(),1):
   if re.search(r'BEGIN (RSA |EC |OPENSSH )?PRIVATE KEY|gh[pousr]_[A-Za-z0-9]{30,}|sb_secret_[A-Za-z0-9]+',line):signals.append(f'{name}:{n}: possible private credential; value omitted')
 if name in manual:status='READ';limit='Read; runtime/device limits still apply.'
 elif name in partial:status='PARTIAL';limit='Selected sections read; remaining semantic paths unchecked in this pass.'
 elif '/vendor/h3/' in name:status='UNCHECKED';limit='Upstream core compiled/fixture-tested as a unit; not a line-by-line upstream algorithm audit.'
 elif binary:status='BINARY';limit='No semantic source review possible; APK/visual validation described separately.'
 else:status='INVENTORIED';limit='Entire file included in text/pattern inventory; manual semantic review not completed.'
 size = '—' if name == 'docs/CRITIC_FILE_COVERAGE.md' else len(data)
 rows.append(f'| `{name}` | {size} | `{sha}` | {status} | {limit} |')
head='''# Full tracked-file coverage register

Baseline: v0.4.5 publication plus 0.4.6 updater follow-up; regenerate using scripts/audit_inventory.py. Every tracked
path is listed, including third-party H3 and binaries; generated dependencies and
ignored build output are not source inventory. Hashes describe working-tree bytes
when generated, not an immutable release attestation. This register does **not**
claim that inventory/pattern scanning equals element-by-element semantic review.

READ = manually read; PARTIAL = only named component sections inspected;
INVENTORIED = full-file automated text/credential-pattern pass only; UNCHECKED =
third-party semantic review not done; BINARY = artifact/visual checks separate.
Tests running a component are reported in CRITIC_REVIEW.md and do not promote it
to manually reviewed. No path silently counts as passed. Consequently the user's
requested exhaustive semantic review is **not complete**; this is the exact gap list.

| File | Bytes | SHA256 prefix | Evidence level | Limitation |
|---|---:|---|---|---|
'''
Path('docs/CRITIC_FILE_COVERAGE.md').write_text(head+'\n'.join(rows)+'\n\nPrivate-credential pattern signals (not a full secret scan):\n'+ ('\n'.join(signals) if signals else 'No matches in tracked text. Publishable keys are not private credentials.')+'\n')
print('Inventory paths:',len(rows),'manual:',len(manual),'partial:',len(partial),'credential signals:',len(signals))
