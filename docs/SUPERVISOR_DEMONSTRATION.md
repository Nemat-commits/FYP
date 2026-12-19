# Two-phone supervisor demonstration

This is real recorder evidence and server-awarded **test** ownership. It is not a fabricated walk, public safety approval, production attestation or league result.

## Before walking

1. Install the current APK on both ARM64 phones. Sign in **before** recording. Do not attempt account changes during an active walk.
2. On Start, tap **Locate me** and wait for an accurate GPS fix outdoors. The marker uses native GPS.
3. Tap **hex → Supervisor test · claims, names & colours**, then enable **Supervisor test mode**. Both phones must enable it. Settings also has a Supervisor test entry, but map location is passed only from the Start hex sheet.
4. Return to Start. Your current genuine H3 resolution-9 hex appears when the authenticated canonical-cell endpoint responds. It is not preloaded worldwide. The current polygon is cached while you remain inside it. Nearby test claims are fetched within 5 km, maximum 500, with 20-second refresh opportunities as GPS changes; **Refresh** explicitly reloads. Keep Show territory on map enabled.
5. Choose safe public walking paths. A cell grants no access to roads, homes, private property or restricted land. Neither participant sees the other's live marker or route.

## Demonstrate claiming and customization

1. Start a **new walk online** after enabling test mode. It receives its own server test ticket, separate from ranked tickets. An older walk cannot be retroactively converted to earn test credit.
2. Walk normally within the same hex for **2–3 minutes**, using a safe path. The claim threshold is at least **1 verified moving minute** inside one cell. Filtering, pauses, cell crossings, poor GPS and gaps can reduce credit. No seated timer or zero-step claim is promised.
3. Tap Finish. Then open **hex → Supervisor test → Sync & refresh test territories**.
4. Read the test receipt. It shows verified/partially verified/rejected and the reason. A successful walk with enough eligible time creates a server-owned test territory.
5. Under the listed **Yours** cell, tap it to enter a name and select Forest/River/Sunrise. Save; return to Start. Your ownership name/colour is immediately available to participating accounts, not subject to ranked publication delay.
6. Your partner walks inside a **different** nearby hex, then repeats Finish/Sync/name/colour. Refresh on both phones. Both test territories should appear.
7. For a takeover demonstration, the challenger must accumulate **more total verified test minutes** in the same cell. Ties retain the earliest contributor. Name/colour resets when ownership changes. Test totals do not decay; daily 6/cell and 45/person minute caps still apply.

## Limits and honest evidence

- Full remote HTTP canonical-cell invocation, physical GPS/step accuracy and this complete two-phone scenario still require device acceptance. SQL tests are not evidence of a physical walk.
- Canonical H3 geometry comes from server-side h3-js 4.2.1. Clients cannot insert polygons/contributions/owners directly. Position is sent to that authenticated endpoint when the current-cell cache misses; this is **not** offline local H3 calculation.
- Verification reuses timestamp/elapsed time, bounded accuracy, non-mock, step/speed/displacement, overlap, active-time and privacy-zone checks. This is not Play Integrity or cryptographic proof of physical presence.
- Exact routes are not included in the shared map. Existing exclusion zones and blocking remain active. A home exclusion can prevent a test claim there.
- Supervisor test mode is explicit opt-in, available to signed-in accounts. It is not an invitation-only private group. Avoid sensitive names or locations. Competitive cells remain unchanged/disabled.
- Test mode has its own members, cells, tickets, receipts, contributions and ownership tables. Current implementation exposes only your private test receipts, while opted-in participants can fetch nearby claim geometry/name/colour.
- Foreground Sync performs test-cell preparation and evidence verification. Notification Finish alone does not complete test verification until the app reopens and syncs.
- If no hex: check test mode, sign-in, GPS fix, internet and territory visibility. If no claim: inspect the receipt and Sync error. Never inject database ownership or synthetic device tracks to make the demonstration pass.

## Automated / live evidence

Backend CI 50440625017 passed full ordered migrations, test scoring/customization/partner-view/replay/owner-guard/league-isolation and existing privacy/concurrency suites. Live `supervisor_demo` and `supervisor_demo_receipt_and_window` migrations were deployed, as was `demo-cells` edge function v1 (explicit bearer authentication inside the handler). The live referee was adapted from its deployed compact SQL; the initial adaptation missed two formatting-dependent substitutions. The correction inserted pending receipts and removed ranked season expiry; the revised rollback test passed. Repository migration 019 contains the full explicit corrected function, not those deployment string patches. No synthetic fixtures were retained.

Final APK evidence: **v0.4.3+43**, source **32ed9fe2c0be71f2d1aac53563fbb0496b24f07a**, Android run **50441268672** passed analysis, widgets, ARM64 compilation, native tests and Latest release publication. Local checksum verified. Android versionCode/versionName now derive from Flutter metadata (43/0.4.3), rather than the historical hardcoded 40 label. Supervisor-screen screenshot is CI-rendered with no invented claim data. Earlier UI test failure was an offscreen lazy ListView assertion; the test now scrolls to verify the same empty-state content. Live post-test counts confirmed zero demo members/contributions/owners and zero activated competitive cells: no synthetic demonstration records remain. Full authenticated edge HTTP/device/two-phone walking acceptance is still unverified.
