# Full tracked-file coverage register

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
| `.github/workflows/backend-tests.yml` | 2220 | `2b827375d5a2` | READ | Read; runtime/device limits still apply. |
| `.github/workflows/build-apk.yml` | 8373 | `f93d742a1c8a` | READ | Read; runtime/device limits still apply. |
| `.github/workflows/publish-release.yml` | 1247 | `e1fdc71594ef` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `.gitignore` | 992 | `c4d0e368464e` | READ | Read; runtime/device limits still apply. |
| `README.md` | 6450 | `cf6405dec099` | READ | Read; runtime/device limits still apply. |
| `analysis_options.yaml` | 151 | `06d62b13d25b` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `android/app/build.gradle` | 2120 | `fcd7c30aaf8e` | READ | Read; runtime/device limits still apply. |
| `android/app/src/main/AndroidManifest.xml` | 3486 | `ca82ec9bc809` | READ | Read; runtime/device limits still apply. |
| `android/app/src/main/cpp/CMakeLists.txt` | 553 | `9f9669f6ff9f` | READ | Read; runtime/device limits still apply. |
| `android/app/src/main/cpp/hex_bridge.cpp` | 425 | `3839cb4348f5` | READ | Read; runtime/device limits still apply. |
| `android/app/src/main/cpp/hex_geometry.hpp` | 1389 | `a8d286dacaf1` | READ | Read; runtime/device limits still apply. |
| `android/app/src/main/cpp/vendor/h3/LICENSE` | 11357 | `c71d239df917` | UNCHECKED | Upstream core compiled/fixture-tested as a unit; not a line-by-line upstream algorithm audit. |
| `android/app/src/main/cpp/vendor/h3/NOTICE` | 568 | `aa869183968d` | UNCHECKED | Upstream core compiled/fixture-tested as a unit; not a line-by-line upstream algorithm audit. |
| `android/app/src/main/cpp/vendor/h3/README.terrastep.md` | 612 | `c946b406ddf2` | UNCHECKED | Upstream core compiled/fixture-tested as a unit; not a line-by-line upstream algorithm audit. |
| `android/app/src/main/cpp/vendor/h3/VERSION` | 6 | `e5d77a995a7d` | UNCHECKED | Upstream core compiled/fixture-tested as a unit; not a line-by-line upstream algorithm audit. |
| `android/app/src/main/cpp/vendor/h3/include/algos.h` | 2027 | `bb8e1d0fc920` | UNCHECKED | Upstream core compiled/fixture-tested as a unit; not a line-by-line upstream algorithm audit. |
| `android/app/src/main/cpp/vendor/h3/include/alloc.h` | 1287 | `93912d09b42e` | UNCHECKED | Upstream core compiled/fixture-tested as a unit; not a line-by-line upstream algorithm audit. |
| `android/app/src/main/cpp/vendor/h3/include/baseCells.h` | 2114 | `a311a03615eb` | UNCHECKED | Upstream core compiled/fixture-tested as a unit; not a line-by-line upstream algorithm audit. |
| `android/app/src/main/cpp/vendor/h3/include/bbox.h` | 1920 | `759613295bde` | UNCHECKED | Upstream core compiled/fixture-tested as a unit; not a line-by-line upstream algorithm audit. |
| `android/app/src/main/cpp/vendor/h3/include/constants.h` | 2812 | `5f4068fa886e` | UNCHECKED | Upstream core compiled/fixture-tested as a unit; not a line-by-line upstream algorithm audit. |
| `android/app/src/main/cpp/vendor/h3/include/coordijk.h` | 3992 | `b2fb2862da23` | UNCHECKED | Upstream core compiled/fixture-tested as a unit; not a line-by-line upstream algorithm audit. |
| `android/app/src/main/cpp/vendor/h3/include/directedEdge.h` | 853 | `20842f27a52f` | UNCHECKED | Upstream core compiled/fixture-tested as a unit; not a line-by-line upstream algorithm audit. |
| `android/app/src/main/cpp/vendor/h3/include/faceijk.h` | 3114 | `38b09744dd36` | UNCHECKED | Upstream core compiled/fixture-tested as a unit; not a line-by-line upstream algorithm audit. |
| `android/app/src/main/cpp/vendor/h3/include/h3Assert.h` | 4418 | `f6f8deb8a332` | UNCHECKED | Upstream core compiled/fixture-tested as a unit; not a line-by-line upstream algorithm audit. |
| `android/app/src/main/cpp/vendor/h3/include/h3Index.h` | 5829 | `160d07ff25a5` | UNCHECKED | Upstream core compiled/fixture-tested as a unit; not a line-by-line upstream algorithm audit. |
| `android/app/src/main/cpp/vendor/h3/include/h3api.h.in` | 26221 | `8daeb6af8b8e` | UNCHECKED | Upstream core compiled/fixture-tested as a unit; not a line-by-line upstream algorithm audit. |
| `android/app/src/main/cpp/vendor/h3/include/iterators.h` | 2718 | `53c20fe29666` | UNCHECKED | Upstream core compiled/fixture-tested as a unit; not a line-by-line upstream algorithm audit. |
| `android/app/src/main/cpp/vendor/h3/include/latLng.h` | 1890 | `cfd290e4934a` | UNCHECKED | Upstream core compiled/fixture-tested as a unit; not a line-by-line upstream algorithm audit. |
| `android/app/src/main/cpp/vendor/h3/include/linkedGeo.h` | 3177 | `fc6800079a59` | UNCHECKED | Upstream core compiled/fixture-tested as a unit; not a line-by-line upstream algorithm audit. |
| `android/app/src/main/cpp/vendor/h3/include/localij.h` | 914 | `a80c10ad2e42` | UNCHECKED | Upstream core compiled/fixture-tested as a unit; not a line-by-line upstream algorithm audit. |
| `android/app/src/main/cpp/vendor/h3/include/mathExtensions.h` | 1448 | `0a831e0702db` | UNCHECKED | Upstream core compiled/fixture-tested as a unit; not a line-by-line upstream algorithm audit. |
| `android/app/src/main/cpp/vendor/h3/include/polyfill.h` | 3216 | `d9b992be33a6` | UNCHECKED | Upstream core compiled/fixture-tested as a unit; not a line-by-line upstream algorithm audit. |
| `android/app/src/main/cpp/vendor/h3/include/polygon.h` | 3449 | `8023aadcf74d` | UNCHECKED | Upstream core compiled/fixture-tested as a unit; not a line-by-line upstream algorithm audit. |
| `android/app/src/main/cpp/vendor/h3/include/polygonAlgos.h` | 7791 | `f75ebacdc194` | UNCHECKED | Upstream core compiled/fixture-tested as a unit; not a line-by-line upstream algorithm audit. |
| `android/app/src/main/cpp/vendor/h3/include/vec2d.h` | 1132 | `25b251bd6199` | UNCHECKED | Upstream core compiled/fixture-tested as a unit; not a line-by-line upstream algorithm audit. |
| `android/app/src/main/cpp/vendor/h3/include/vec3d.h` | 1049 | `f4ef6ad20220` | UNCHECKED | Upstream core compiled/fixture-tested as a unit; not a line-by-line upstream algorithm audit. |
| `android/app/src/main/cpp/vendor/h3/include/vertex.h` | 1446 | `d5e6729d79d1` | UNCHECKED | Upstream core compiled/fixture-tested as a unit; not a line-by-line upstream algorithm audit. |
| `android/app/src/main/cpp/vendor/h3/include/vertexGraph.h` | 1981 | `1e7878ebb504` | UNCHECKED | Upstream core compiled/fixture-tested as a unit; not a line-by-line upstream algorithm audit. |
| `android/app/src/main/cpp/vendor/h3/lib/algos.c` | 46258 | `de8426571bf4` | UNCHECKED | Upstream core compiled/fixture-tested as a unit; not a line-by-line upstream algorithm audit. |
| `android/app/src/main/cpp/vendor/h3/lib/baseCells.c` | 37635 | `cb7915eb3fa3` | UNCHECKED | Upstream core compiled/fixture-tested as a unit; not a line-by-line upstream algorithm audit. |
| `android/app/src/main/cpp/vendor/h3/lib/bbox.c` | 11742 | `31a5338fe6de` | UNCHECKED | Upstream core compiled/fixture-tested as a unit; not a line-by-line upstream algorithm audit. |
| `android/app/src/main/cpp/vendor/h3/lib/coordijk.c` | 18112 | `f4b8897d2967` | UNCHECKED | Upstream core compiled/fixture-tested as a unit; not a line-by-line upstream algorithm audit. |
| `android/app/src/main/cpp/vendor/h3/lib/directedEdge.c` | 10675 | `e44c3f4c3468` | UNCHECKED | Upstream core compiled/fixture-tested as a unit; not a line-by-line upstream algorithm audit. |
| `android/app/src/main/cpp/vendor/h3/lib/faceijk.c` | 34705 | `3c314d8e7011` | UNCHECKED | Upstream core compiled/fixture-tested as a unit; not a line-by-line upstream algorithm audit. |
| `android/app/src/main/cpp/vendor/h3/lib/h3Assert.c` | 1073 | `011e5fa3f87f` | UNCHECKED | Upstream core compiled/fixture-tested as a unit; not a line-by-line upstream algorithm audit. |
| `android/app/src/main/cpp/vendor/h3/lib/h3Index.c` | 49484 | `8d11bce63f4e` | UNCHECKED | Upstream core compiled/fixture-tested as a unit; not a line-by-line upstream algorithm audit. |
| `android/app/src/main/cpp/vendor/h3/lib/iterators.c` | 11234 | `d350e99250ff` | UNCHECKED | Upstream core compiled/fixture-tested as a unit; not a line-by-line upstream algorithm audit. |
| `android/app/src/main/cpp/vendor/h3/lib/latLng.c` | 15818 | `a439e2332683` | UNCHECKED | Upstream core compiled/fixture-tested as a unit; not a line-by-line upstream algorithm audit. |
| `android/app/src/main/cpp/vendor/h3/lib/linkedGeo.c` | 12538 | `9c2f23a634c8` | UNCHECKED | Upstream core compiled/fixture-tested as a unit; not a line-by-line upstream algorithm audit. |
| `android/app/src/main/cpp/vendor/h3/lib/localij.c` | 26407 | `aa6498889562` | UNCHECKED | Upstream core compiled/fixture-tested as a unit; not a line-by-line upstream algorithm audit. |
| `android/app/src/main/cpp/vendor/h3/lib/mathExtensions.c` | 1177 | `2c47ffadfaf3` | UNCHECKED | Upstream core compiled/fixture-tested as a unit; not a line-by-line upstream algorithm audit. |
| `android/app/src/main/cpp/vendor/h3/lib/polyfill.c` | 35185 | `06448ef6b6a6` | UNCHECKED | Upstream core compiled/fixture-tested as a unit; not a line-by-line upstream algorithm audit. |
| `android/app/src/main/cpp/vendor/h3/lib/polygon.c` | 9776 | `c3ba56a3a4d3` | UNCHECKED | Upstream core compiled/fixture-tested as a unit; not a line-by-line upstream algorithm audit. |
| `android/app/src/main/cpp/vendor/h3/lib/vec2d.c` | 2162 | `5dd0dfee86a5` | UNCHECKED | Upstream core compiled/fixture-tested as a unit; not a line-by-line upstream algorithm audit. |
| `android/app/src/main/cpp/vendor/h3/lib/vec3d.c` | 1617 | `fb2a640fd3c1` | UNCHECKED | Upstream core compiled/fixture-tested as a unit; not a line-by-line upstream algorithm audit. |
| `android/app/src/main/cpp/vendor/h3/lib/vertex.c` | 13648 | `29793c873029` | UNCHECKED | Upstream core compiled/fixture-tested as a unit; not a line-by-line upstream algorithm audit. |
| `android/app/src/main/cpp/vendor/h3/lib/vertexGraph.c` | 7231 | `0bf62b3d140c` | UNCHECKED | Upstream core compiled/fixture-tested as a unit; not a line-by-line upstream algorithm audit. |
| `android/app/src/main/kotlin/com/terrastep/fyp/MainActivity.kt` | 23206 | `1958d9ef5ee2` | PARTIAL | Selected sections read; remaining semantic paths unchecked in this pass. |
| `android/app/src/main/kotlin/com/terrastep/fyp/db/Entities.kt` | 1921 | `c49550fbb608` | READ | Read; runtime/device limits still apply. |
| `android/app/src/main/kotlin/com/terrastep/fyp/db/TerrastepDatabase.kt` | 2458 | `9609ae7cb845` | READ | Read; runtime/device limits still apply. |
| `android/app/src/main/kotlin/com/terrastep/fyp/db/WalkDao.kt` | 1697 | `177db0374835` | READ | Read; runtime/device limits still apply. |
| `android/app/src/main/kotlin/com/terrastep/fyp/geo/LocalHex.kt` | 252 | `775c498faee8` | READ | Read; runtime/device limits still apply. |
| `android/app/src/main/kotlin/com/terrastep/fyp/gpx/GpxFileWriter.kt` | 8244 | `ff9c7d01a252` | READ | Read; runtime/device limits still apply. |
| `android/app/src/main/kotlin/com/terrastep/fyp/gpx/RoutePrivacy.kt` | 1871 | `52194a576932` | READ | Read; runtime/device limits still apply. |
| `android/app/src/main/kotlin/com/terrastep/fyp/security/AuthBrowserPolicy.kt` | 589 | `617e623bfc73` | READ | Read; runtime/device limits still apply. |
| `android/app/src/main/kotlin/com/terrastep/fyp/security/LocalAccess.kt` | 235 | `445a3e001924` | READ | Read; runtime/device limits still apply. |
| `android/app/src/main/kotlin/com/terrastep/fyp/security/SessionVault.kt` | 2413 | `a31c259617ae` | READ | Read; runtime/device limits still apply. |
| `android/app/src/main/kotlin/com/terrastep/fyp/sensors/GpsFixPolicy.kt` | 1777 | `2e52873c9d5d` | READ | Read; runtime/device limits still apply. |
| `android/app/src/main/kotlin/com/terrastep/fyp/sensors/LocationTrackerManager.kt` | 4944 | `9ccf4b216ecb` | READ | Read; runtime/device limits still apply. |
| `android/app/src/main/kotlin/com/terrastep/fyp/sensors/StepCounterManager.kt` | 5712 | `be03cc26e1ec` | READ | Read; runtime/device limits still apply. |
| `android/app/src/main/kotlin/com/terrastep/fyp/sensors/TrackingCadence.kt` | 333 | `690ed119776a` | READ | Read; runtime/device limits still apply. |
| `android/app/src/main/kotlin/com/terrastep/fyp/service/WalkRecorderService.kt` | 25996 | `2d9ade358722` | READ | Read; runtime/device limits still apply. |
| `android/app/src/main/kotlin/com/terrastep/fyp/sync/OutboxWorker.kt` | 6111 | `5da208e105df` | READ | Read; runtime/device limits still apply. |
| `android/app/src/main/kotlin/com/terrastep/fyp/updates/AppUpdater.kt` | 9455 | `63da302f0997` | READ | Read; runtime/device limits still apply. |
| `android/app/src/main/kotlin/com/terrastep/fyp/updates/UpdatePolicy.kt` | 1626 | `ee5339ebb05d` | READ | Read; runtime/device limits still apply. |
| `android/app/src/main/res/drawable/ic_launcher_foreground.xml` | 551 | `f25227d9c11c` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml` | 341 | `678da6560d83` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `android/app/src/main/res/mipmap-hdpi/ic_launcher.png` | 544 | `6a7c8f0d703e` | BINARY | No semantic source review possible; APK/visual validation described separately. |
| `android/app/src/main/res/mipmap-mdpi/ic_launcher.png` | 442 | `c7c0c0189145` | BINARY | No semantic source review possible; APK/visual validation described separately. |
| `android/app/src/main/res/mipmap-xhdpi/ic_launcher.png` | 721 | `e14aa4090492` | BINARY | No semantic source review possible; APK/visual validation described separately. |
| `android/app/src/main/res/mipmap-xxhdpi/ic_launcher.png` | 1031 | `4d470bf22d5c` | BINARY | No semantic source review possible; APK/visual validation described separately. |
| `android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png` | 1443 | `3c34e1f298d0` | BINARY | No semantic source review possible; APK/visual validation described separately. |
| `android/app/src/main/res/values/colors.xml` | 121 | `8826960f371f` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `android/app/src/main/res/values/styles.xml` | 690 | `5bb1f6673e41` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `android/app/src/main/res/xml/file_paths.xml` | 281 | `3c50bbd39fff` | READ | Read; runtime/device limits still apply. |
| `android/app/src/test/kotlin/com/terrastep/fyp/TrackingCadenceTest.kt` | 611 | `7f4539eb98e1` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `android/app/src/test/kotlin/com/terrastep/fyp/gpx/GpxFileWriterTest.kt` | 3479 | `c754388928f3` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `android/app/src/test/kotlin/com/terrastep/fyp/security/AuthBrowserPolicyTest.kt` | 902 | `edcd5e541615` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `android/app/src/test/kotlin/com/terrastep/fyp/security/LocalAccessTest.kt` | 498 | `aaf38b38961a` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `android/app/src/test/kotlin/com/terrastep/fyp/sensors/GpsFixPolicyTest.kt` | 2389 | `c3b45f404fb6` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `android/app/src/test/kotlin/com/terrastep/fyp/updates/UpdatePolicyTest.kt` | 2455 | `89c638368109` | READ | Read; runtime/device limits still apply. |
| `android/build.gradle` | 322 | `018d24d1d085` | READ | Read; runtime/device limits still apply. |
| `android/gradle.properties` | 156 | `1ad2d31ad815` | READ | Read; runtime/device limits still apply. |
| `android/gradle/wrapper/gradle-wrapper.jar` | 43453 | `cb0da6751c2b` | BINARY | No semantic source review possible; APK/visual validation described separately. |
| `android/gradle/wrapper/gradle-wrapper.properties` | 250 | `712d9bc912d4` | READ | Read; runtime/device limits still apply. |
| `android/gradlew` | 8714 | `bf2ca3f9d7c4` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `android/settings.gradle` | 868 | `4a1ff89ac5ff` | READ | Read; runtime/device limits still apply. |
| `docs/ACCOUNT_BACKUP_FOLLOWUP.md` | 3976 | `1f7ba969045a` | READ | Read; runtime/device limits still apply. |
| `docs/APP_UPDATES.md` | 8479 | `8ed5851fc62e` | READ | Read; runtime/device limits still apply. |
| `docs/AUDIT_REMEDIATION.md` | 8862 | `3af1c2b16c43` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `docs/CRITIC_FILE_COVERAGE.md` | — | `self: not hashed` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `docs/CRITIC_REVIEW.md` | 27963 | `3b78a0eae0e8` | READ | Read; runtime/device limits still apply. |
| `docs/FULL_PRODUCT_PROGRESS.md` | 12602 | `65bc1ddb94f9` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `docs/PILOT_OPERATIONS.md` | 10473 | `10e412648e85` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `docs/PRODUCT_PLAN_REFERENCE.txt` | 84098 | `c2545c689202` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `docs/SUPABASE_SETUP_AND_SECOND_REVIEW.md` | 30393 | `8bc2f52e2f1a` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `docs/SUPERVISOR_DEMONSTRATION.md` | 4029 | `a3d29ebe0482` | READ | Read; runtime/device limits still apply. |
| `docs/TERRASTEP_IMPLEMENTATION.md` | 28669 | `f1e57eee3510` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `docs/screenshots/account.png` | 127758 | `66a29e8b2c0b` | BINARY | No semantic source review possible; APK/visual validation described separately. |
| `docs/screenshots/app-updates.png` | 117883 | `f01c400a8a62` | BINARY | No semantic source review possible; APK/visual validation described separately. |
| `docs/screenshots/league.png` | 157330 | `8da2bf842799` | BINARY | No semantic source review possible; APK/visual validation described separately. |
| `docs/screenshots/me.png` | 190353 | `c4f2c1f63d4c` | BINARY | No semantic source review possible; APK/visual validation described separately. |
| `docs/screenshots/settings.png` | 153649 | `940f4132f71a` | BINARY | No semantic source review possible; APK/visual validation described separately. |
| `docs/screenshots/start-layout.png` | 139904 | `bdc50450099f` | BINARY | No semantic source review possible; APK/visual validation described separately. |
| `docs/screenshots/supervisor-test.png` | 183389 | `da4356b0714a` | BINARY | No semantic source review possible; APK/visual validation described separately. |
| `docs/screenshots/territory.png` | 53600 | `0a782edf5b42` | BINARY | No semantic source review possible; APK/visual validation described separately. |
| `lib/core/app_config.dart` | 831 | `16908292809e` | READ | Read; runtime/device limits still apply. |
| `lib/core/design.dart` | 4637 | `0b4275bd562a` | READ | Read; runtime/device limits still apply. |
| `lib/main.dart` | 1084 | `e6cacbdea41b` | READ | Read; runtime/device limits still apply. |
| `lib/services/cloud_service.dart` | 27366 | `0b214de38174` | PARTIAL | Selected sections read; remaining semantic paths unchecked in this pass. |
| `lib/services/native_tracker_bridge.dart` | 2806 | `c70e84a649be` | READ | Read; runtime/device limits still apply. |
| `lib/services/territory_cache.dart` | 2265 | `ca6c809f5c55` | READ | Read; runtime/device limits still apply. |
| `lib/services/update_service.dart` | 1146 | `0d2533296bac` | READ | Read; runtime/device limits still apply. |
| `lib/ui/first_run_gate.dart` | 3098 | `9d993497f21a` | READ | Read; runtime/device limits still apply. |
| `lib/ui/home_shell.dart` | 2719 | `eb813e57be89` | READ | Read; runtime/device limits still apply. |
| `lib/ui/screens/account_screen.dart` | 6885 | `738e8d1d423a` | READ | Read; runtime/device limits still apply. |
| `lib/ui/screens/app_updates_screen.dart` | 4458 | `cedcd2d7a625` | READ | Read; runtime/device limits still apply. |
| `lib/ui/screens/gpx_history_screen.dart` | 12593 | `119cf5e9abd0` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `lib/ui/screens/league_screen.dart` | 6911 | `8251b2285d01` | READ | Read; runtime/device limits still apply. |
| `lib/ui/screens/live_map_screen.dart` | 26131 | `a84e9b6d8918` | PARTIAL | Selected sections read; remaining semantic paths unchecked in this pass. |
| `lib/ui/screens/private_zone_picker.dart` | 4230 | `084f664937c5` | READ | Read; runtime/device limits still apply. |
| `lib/ui/screens/settings_screen.dart` | 21890 | `4d2805c26eb8` | PARTIAL | Selected sections read; remaining semantic paths unchecked in this pass. |
| `lib/ui/screens/territory_screen.dart` | 4524 | `e6b325e36d17` | READ | Read; runtime/device limits still apply. |
| `lib/ui/screens/user_screen.dart` | 10655 | `f36adbe8681c` | READ | Read; runtime/device limits still apply. |
| `lib/ui/widgets/walk_dashboard.dart` | 6325 | `743e6924216c` | READ | Read; runtime/device limits still apply. |
| `pubspec.yaml` | 448 | `e22b566ab5f1` | READ | Read; runtime/device limits still apply. |
| `releases/README.md` | 1664 | `01ba13fca7ed` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `releases/SHA256SUMS` | 107 | `c5d5cedf41fa` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `releases/build-info.json` | 369 | `0a3e7fef344a` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `releases/terrastep-milestone30-arm64.apk` | 95557313 | `27963ea26c16` | BINARY | No semantic source review possible; APK/visual validation described separately. |
| `scripts/audit_inventory.py` | 5627 | `476a7a4f3fc0` | READ | Read; runtime/device limits still apply. |
| `scripts/check_milestone_scope.py` | 1872 | `04ab14a73fcb` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `scripts/publish_apk_release.sh` | 3625 | `44afdf16b2b3` | READ | Read; runtime/device limits still apply. |
| `scripts/setup-android-signing.ps1` | 3234 | `3400df492e35` | READ | Read; runtime/device limits still apply. |
| `scripts/test_apk_metadata.py` | 2347 | `ab54fa368eff` | READ | Read; runtime/device limits still apply. |
| `scripts/test_local_hex.py` | 2127 | `1c6932b0e51a` | READ | Read; runtime/device limits still apply. |
| `scripts/test_local_migrations.py` | 1522 | `0eaaf88e411a` | READ | Read; runtime/device limits still apply. |
| `scripts/test_referee_concurrency.py` | 4396 | `a0d1c7c80423` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `scripts/verify_apk_metadata.py` | 1510 | `36bcdc530c8c` | READ | Read; runtime/device limits still apply. |
| `supabase/functions/demo-cells/index.ts` | 2346 | `e0aa853466b8` | READ | Read; runtime/device limits still apply. |
| `supabase/migrations/202611140001_reset_foundation.sql` | 6790 | `1fd1ddabf40e` | READ | Read; runtime/device limits still apply. |
| `supabase/migrations/202611140002_function_grants.sql` | 416 | `4fccb91c8f14` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `supabase/migrations/202611140003_referee.sql` | 16019 | `6f58245999ab` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `supabase/migrations/202611140004_account_deletion.sql` | 453 | `4b312069c5df` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `supabase/migrations/202611140005_operations.sql` | 4011 | `48df7b702d27` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `supabase/migrations/202611140006_referee_hardening.sql` | 1551 | `b79dcca05ede` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `supabase/migrations/202611140007_private_ranked_export.sql` | 692 | `26243fd6aec3` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `supabase/migrations/202611140008_personalization.sql` | 3854 | `5de7bc837fb6` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `supabase/migrations/202611140009_fitness_and_rules.sql` | 4300 | `c00df38aac88` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `supabase/migrations/202611140010_final_invariants.sql` | 2335 | `8b584442a9ba` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `supabase/migrations/202611140011_receipt_consistency.sql` | 1037 | `6e60548ae4cf` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `supabase/migrations/202611140012_pending_explanation.sql` | 469 | `015b158d969c` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `supabase/migrations/202611140013_batched_publication.sql` | 762 | `f55576cc0723` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `supabase/migrations/202611140014_day_boundary_attribution.sql` | 2396 | `07562f96abe6` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `supabase/migrations/202611140015_privacy_and_referee_review.sql` | 13366 | `88cc6ad49545` | PARTIAL | Selected sections read; remaining semantic paths unchecked in this pass. |
| `supabase/migrations/202611140016_league_read_model.sql` | 2697 | `8c71dae31a81` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `supabase/migrations/202611140017_exact_season_finalization.sql` | 2988 | `971746245729` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `supabase/migrations/202611140018_private_gpx_backups.sql` | 780 | `c78c5d4ee99b` | READ | Read; runtime/device limits still apply. |
| `supabase/migrations/202611140019_supervisor_demo.sql` | 15578 | `8f0977b38066` | PARTIAL | Selected sections read; remaining semantic paths unchecked in this pass. |
| `supabase/tests/audit_privacy_regressions.sql` | 4238 | `8d5eef89eb96` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `supabase/tests/ci_bootstrap.sql` | 1445 | `7eeb176f49da` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `supabase/tests/day_and_publication_boundaries.sql` | 3232 | `5f585e808f8a` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `supabase/tests/final_regressions.sql` | 4122 | `b809defccd81` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `supabase/tests/final_security.sql` | 1622 | `70ba88bd2f90` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `supabase/tests/foundation_security.sql` | 1057 | `13984576eb79` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `supabase/tests/gpx_backup_security.sql` | 1307 | `5934047d3528` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `supabase/tests/league_metadata.sql` | 700 | `b786ceecbe93` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `supabase/tests/referee_integration.sql` | 3375 | `7f7f71a97190` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `supabase/tests/rls_two_accounts.sql` | 1636 | `a5c56daa5a2b` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `supabase/tests/scoring_limits.sql` | 3451 | `13fe762565db` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `supabase/tests/season_finalization.sql` | 1618 | `e8132d40aa9d` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `supabase/tests/second_review_negative_evidence.sql` | 2550 | `2a18d421e290` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `supabase/tests/supervisor_demo.sql` | 3167 | `12670d2fd91b` | READ | Read; runtime/device limits still apply. |
| `test/app_updates_screen_test.dart` | 4352 | `6b0d42c34f07` | READ | Read; runtime/device limits still apply. |
| `test/first_run_gate_test.dart` | 1085 | `2c2a4c5207d4` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `test/google_auth_test.dart` | 4269 | `d3c5f94e736b` | READ | Read; runtime/device limits still apply. |
| `test/gpx_history_screen_test.dart` | 1988 | `c3c440852f8f` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `test/live_map_screen_test.dart` | 3309 | `12954e9b1f49` | READ | Read; runtime/device limits still apply. |
| `test/product_shell_test.dart` | 2401 | `d6256bc26e28` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `test/territory_cache_test.dart` | 950 | `50084dc5923d` | READ | Read; runtime/device limits still apply. |
| `test/territory_screen_test.dart` | 833 | `dea6d4eb473e` | READ | Read; runtime/device limits still apply. |
| `test/ui_preview_test.dart` | 3958 | `1767b2070437` | READ | Read; runtime/device limits still apply. |
| `test/update_service_test.dart` | 2271 | `911c0da7958b` | READ | Read; runtime/device limits still apply. |
| `test/user_screen_test.dart` | 2752 | `f0a6e2851491` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `test/walk_dashboard_test.dart` | 3351 | `38318e8b0cc0` | READ | Read; runtime/device limits still apply. |
| `tools/pilot-cells/district.mjs` | 1451 | `1877549b9a25` | READ | Read; runtime/device limits still apply. |
| `tools/pilot-cells/district.test.mjs` | 524 | `dfdb46f0d0bf` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `tools/pilot-cells/generate.mjs` | 1605 | `2ca8fdbc7ad4` | READ | Read; runtime/device limits still apply. |
| `tools/pilot-cells/generate.test.mjs` | 766 | `1a28cd47e89c` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `tools/pilot-cells/package-lock.json` | 609 | `9485e9c62ed8` | INVENTORIED | Entire file included in text/pattern inventory; manual semantic review not completed. |
| `tools/pilot-cells/package.json` | 158 | `070a7a54706a` | READ | Read; runtime/device limits still apply. |

Private-credential pattern signals (not a full secret scan):
No matches in tracked text. Publishable keys are not private credentials.
