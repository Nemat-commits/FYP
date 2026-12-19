# Account backup and Start follow-up

- Removes Start wordmark; increases dashboard whitespace and adds a subtle static gradient. Start-layout screenshot uses an explicitly substituted plain map background: it is not a native Mapbox/device screenshot.
- Account history merges cloud summaries with local activities by session ID, avoiding double-counting after reinstall.
- Exact GPX backup is explicit opt-in per account/device under Me > Private backup. Enable and Sync on the original device **before** uninstalling. Old local-only files cannot be recovered by a new implementation.
- Private GPX rows require owner RLS, account/activity foreign keys, size bounds and cascade deletion. Never included in public map/league RPCs. Migration `202611140018_private_gpx_backups.sql` must be deployed before use. Deployed live as `private_gpx_backups`; rollback-only owner-read, foreign-read/write rejection and account-deletion cascade checks passed. No fixtures retained.
- Cloud Activity history can inspect the backed-up XML or restore/save the original through Android's share/save destinations. Restored files are cache copies, not fabricated recorder sessions or ranked evidence.
- GPX currently uploads through foreground Sync. Native notification-finish worker continues backing up summaries; reopen and Sync for exact GPX. No claim of background route upload or encryption beyond provider storage/device protections.
- Google OAuth consent branding and test-user/publishing restrictions are provider settings, not Flutter strings. Need exact friend's error to distinguish test-user restriction, provider configuration, account linking and connectivity. Do not disable email verification as a workaround. SMTP delivery remains unresolved.
- Territory remains closed until human-reviewed safe cells are admitted. No walking fixture automatically becomes a cell. Territory sheet now explains eligible minutes, daily limits and competition opt-in. Activity receipts show server decisions; no fabricated points.

Acceptance still needed: real two-device/reinstall GPX restoration, interrupted upload/retry, sign-out races, large files, original-route disclosure, provider login and physical Mapbox/GPS behavior. Never uninstall the only local originals before confirming backed-up XML opens from cloud history.

Validation: Android CI **50434606087** passed analysis, widgets, native tests, ARM64 build and Latest release publication. Backend CI **50434544175** passed ordered migrations, SQL security suites (including GPX isolation) and referee concurrency tests. APK checksum verified after pulling bot publication. This is not two-device acceptance.

## Sparse territory/cache follow-up

Source 37819cb, Android run 50436349346 passed analysis, widgets (including sparse geometry/account cache tests), native tests, APK build and Latest release publication. Generator Node tests pass. Territory map reads share a five-minute memory-only per-owner cache and an in-flight request; account changes clear data. Current-cell containment is calculated locally from already-fetched polygons, not sent to a new location RPC. Owned cells retain server-neutralized blocked-owner geometry. The visibility preference persists locally.

**Incomplete district activation:** `tools/pilot-cells/district.mjs` accepts a supplied Polygon/MultiPolygon district boundary and emits genuine resolution-9 unreviewed test candidates. No district boundary/candidate dataset has been installed; no district cells or test scores were activated. GitHub geoBoundaries source returned a Git LFS pointer, not boundary geometry. A usable licensed district boundary is still required. The existing map endpoint still fetches all reviewed pilot features on cache misses; this is not viewport pagination, server/CDN caching or a demonstrated district-scale load solution. No database performance/battery claim is made. Test-only candidate geometry is not yet wired as a separate runtime map/scoring layer.
