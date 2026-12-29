# Two-phone territory acceptance

## Current app flow (0.4.6+46)

1. Install the latest ARM64 APK on both phones. The current polygon itself does
   not require accounts, claiming or internet. Use **Locate me**, wait for a GPS
   fix, and keep **Territory → Show territory on map** enabled. Basemap availability
   is separate: no offline basemap package is shipped.
2. For claiming, sign in before starting. Open **Territory → My territories**
   (or Settings → My territories) and enable **Claim territory**. This publishes
   claimed cells/names/colours to nearby participating accounts, not a private group.
3. Start a new walk online to acquire a server ticket. Walk only along a safe,
   permitted path; territory grants no access to land. At least one verified moving
   minute inside a cell is required. Filtering/crossings/gaps can reduce credit.
4. Finish, then open **My territories → Sync & refresh**. A verified receipt is
   necessary; time/steps in the dashboard alone are not a claim.
5. Edit a cell marked **Yours**, set a name and colour, and refresh the other phone
   within 5 km. Maximum 500 nearby claims are returned. Claims use immediate
   publication, unlike ranked League's delayed snapshots.
6. Takeovers require more cumulative verified minutes; ties favour the earliest
   contribution. Names/colours reset on takeover. Daily caps: six minutes/cell,
   45/person. These separate claim totals do not decay or award ranked League score.

## Evidence and limits

- Android vendors canonical Uber H3 4.2.1 for local display; the edge function uses
  h3-js 4.2.1 to register canonical server geometry when verifying a walk. The phone
  cannot directly write ownership/contributions. No synthetic device walks are used.
- Notification Finish persists locally, but this separate claim verification still
  requires foreground sync. An offline-started walk remains fitness, not a promise
  of a later competitive claim.
- Real GPS/step filtering, screen-off walking, two-phone visibility/takeover,
  battery, process death and Android update installation remain unchecked on devices.
- Claims are not invitation-only. Current admission/privacy/withdrawal differences
  from the adult ranked pilot are recorded as blockers in CRITIC_REVIEW.md.
- If no polygon, check GPS fix and visibility. If no claim, inspect the sync error
  and receipt; never insert ownership or fabricated routes to make a demo pass.

## Historical build evidence (not current UI instructions)


Backend CI 50440625017 passed full ordered migrations, test scoring/customization/partner-view/replay/owner-guard/league-isolation and existing privacy/concurrency suites. Live `supervisor_demo` and `supervisor_demo_receipt_and_window` migrations were deployed, as was `demo-cells` edge function v1 (explicit bearer authentication inside the handler). The live referee was adapted from its deployed compact SQL; the initial adaptation missed two formatting-dependent substitutions. The correction inserted pending receipts and removed ranked season expiry; the revised rollback test passed. Repository migration 019 contains the full explicit corrected function, not those deployment string patches. No synthetic fixtures were retained.

Final APK evidence: **v0.4.3+43**, source **32ed9fe2c0be71f2d1aac53563fbb0496b24f07a**, Android run **50441268672** passed analysis, widgets, ARM64 compilation, native tests and Latest release publication. Local checksum verified. Android versionCode/versionName now derive from Flutter metadata (43/0.4.3), rather than the historical hardcoded 40 label. Supervisor-screen screenshot is CI-rendered with no invented claim data. Earlier UI test failure was an offscreen lazy ListView assertion; the test now scrolls to verify the same empty-state content. Live post-test counts confirmed zero demo members/contributions/owners and zero activated competitive cells: no synthetic demonstration records remain. Full authenticated edge HTTP/device/two-phone walking acceptance is still unverified.
