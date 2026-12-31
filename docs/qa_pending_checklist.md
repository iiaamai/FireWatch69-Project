# FireWatch 69 - Remaining QA checklist

Updated December 31, 2026 (PHT), development, Firebase notification revision. This is the repository's consolidated regression and manual QA plan. A commit labeled QA Pending is not a release approval. Keep recorded baseline passes distinct from retesting on the combined build; check off a case only with evidence on the intended environment.

## Build and test checkpoint

| Revision(s) | Scope | QA status |
| --- | --- | --- |
| `79dc3e3`, `9cb74af`, `b732668`, `d42d5bf`, `0bbdfb8` | Mapbox, SOS delivery and saved sessions | Earlier SOS/picker/session passes reported; combined regression below |
| `378f253`, `d71f253`, `3b24892` | Web address/location picker and current location | Web picker QA passed at baseline; smoke regression only |
| `8f7c787` | Shared selectors and web UX | Pending remaining Flutter and cross-client regression; do not repeat passed Web scenarios as new work |
| `a9d18cd` | Multi-team live responder tracking | Manual QA passed per recorded backlog; regression with new routing/ETA |
| `cce1e9f`, `af54de6`, `a07e3bf`, `c9385a8` | LiveKit access, lag and fullscreen playback | Web freezing was reported; final browser/video regression not confirmed |
| `8f08b80` | Responder routing and authorized ETA | Manual QA pending |
| Firebase notification revision (this commit) | Firebase FCM on Web, Resident and Responder/API | Manual delivery and authorization QA pending |

Automated evidence on December 31: Resident Flutter 8/8 and Responder Flutter 13/13 passed and both Android debug APKs built; Web 8/8 (5 location picker and 3 Firebase worker tests), production build and focused push/config lint passed. Server push tests 3/3; full server suite 60/61. The one failure is `server/tests/liveTokens.test.js:148` (expected 403, received 200). The fixture creates another active assignment but does not end the original assignment; verify intended multi-team access and verify actual removal revokes access instead of weakening authorization. Two existing React effect lint findings are still open. No actual FCM delivery, deployed version, or physical device QA is proven by these results.

## Before manual QA

- [ ] Use an authorized test/staging incident dataset; no live emergency calls or notifications to real users. Record API commit, Web deployment URL/revision, apk versions, test accounts/roles, devices, Android versions, browser versions and test time. Use the same API for all three clients.
- [ ] Confirm configured Mapbox/LiveKit/FCM credentials and network; do not expose values in screenshots or logs. Test Web in Chrome/Edge over HTTPS or localhost (service workers require a secure context). Configure Web public Firebase values/VAPID and both Android packages with their matching `android/app/google-services.json` and public `.env` settings. Keep server Firebase service-account values server-side and local config out of Git.
- [ ] Verify the generated Web worker/config are served, Android notification permission is granted, and registered test targets are associated with their signed-in account. Record actual push delivery separately from inbox persistence.
- [ ] Re-run the failing LiveKit authorization test with a correctly modeled removal fixture; distinguish multiple active teams from an ended assignment. Do not mark QA passed merely by changing an assertion.

## 1. Shared Flutter and Web UI / SOS regression

- [ ] Resident: registration/profile and SOS open the shared location picker; search, fixed center pin, auto-location, loading/cancel, explicit confirm and back work on small screens and with keyboard open. Incident pin vs plain address pin is correct. No extra House/Building, Unit or Landmark fields.
- [ ] Resident and Guest: GPS centers SOS preview and enables send for a usable point (approximate clearly labeled); manual adjustment wins over a late GPS fix; cancel retains draft. No guessed location or automatic submission.
- [ ] Confirm and Send SOS creates exactly one server-confirmed report and preserves the exact chosen coordinates on Web and assigned Responder; test denied GPS, offline/map failure, retry and duplicate taps. Do not submit guessed coordinates.
- [ ] Resident severity chips and Responder search by incident code/address remain usable; Responder All/Unread/Urgent notification filters and tab scope work.
- [ ] Smoke Web selectors, searchable team/user options, location pickers, record dialogs and loading/empty/error states; check browser back/forward routes and radius/pin rendering without reopening already-passed baseline cases unnecessarily.
- [ ] Both Flutter apps restore an existing session without a login flash; denied or expired credentials state is safe.

## 2. Incident assignment and live tracking regression

- [ ] Resident/Guest SOS -> official review -> first team assignment -> Responder En Route / On Scene -> containment/resolution/closure. Each confirmed status is reflected in incident history and relevant clients.
- [ ] Original team requests reinforcement with a note; official/admin assigns available additional team(s). Original assignment remains active, request clears after assignment, each team has at most one active incident.
- [ ] Responder foreground GPS updates own marker; both assigned teams appear separately to authorized officials/admins and the resident who reported that active incident. Unrelated Residents/Responders and Guests do not obtain precise team locations.
- [ ] Verify stale/unavailable locations, GPS permission denial, network disconnect/reconnect, and stopping sharing on assignment removal, closure, or sign-out. Coordinates never fall back to fabricated points.
- [ ] Confirm role-scoped LiveKit access remains correct for the original and reinforcement teams and denies removed, unrelated and closed-incident access.

## 3. LiveKit Web playback and reconnection

- [ ] Start one controlled test stream from Resident and Guest separately. Observe Responder and both Web views (dashboard active-feed panel and incident details) concurrently; compare against mobile and previously smooth baseline. Verify audio/video continuity, time to first frame, freezes and recovery for at least 2-3 minutes, with timestamps and browser/media stats where available.
- [ ] Expand/contract Web playback repeatedly in both views; switching tabs/layouts must not create new room sessions, black frames, duplicated audio or permanent freezes. Verify the resident publisher is not restarted by Web viewer actions.
- [ ] Verify Responder rotatable fullscreen and back restoration; no stream interruption or playback regression.
- [ ] Exercise controlled network interruption/recovery, changing publisher camera, permission denial, token expiry, ended streams and unauthorized viewer access. Live stream status and elapsed timer must update accurately.
- [ ] Test two active incidents and multiple authorized teams; switching incident viewers must not mix video/identities. Record any Web-only choppiness/freezing before sign-off.

## 4. Mapbox routing, navigation and ETA

- [ ] Start navigation for assigned incident from a real usable GPS fix; route connects correct longitude/latitude origin to the saved incident pin and shows realistic route distance and estimated travel time. Verify route updates as responder moves or deviates, without excessive requests/jumps.
- [ ] In Responder, End Navigation / back and manual En Route and On Scene actions remain available and correct. Route availability does not auto-change incident status.
- [ ] On Web Track Responders and incident map, approved ETA/route progress are correctly scoped and labeled as estimates; verify freshness and independent values for original and reinforcement team.
- [ ] For denied/disabled GPS, stale fix, routing-service failure, no route and offline conditions, show a useful fallback rather than a fake route/distance/ETA; restore when available.
- [ ] Verify unauthorized users cannot write route estimates or read precise tracking outside assignment/incident ownership; closed/removed assignment stops updates.

## 5. Firebase push notifications across all clients

- [ ] With signed-in test Resident, Responder and official/admin Web, allow notification permission and verify correct registration. Disable/re-enable preference, deny OS/browser permission, and sign out/in or switch accounts; test stale target removal. No alerts from previous account or unrelated incident.
- [ ] Test new Resident and Guest SOS: authorized officials/admins receive one notification per recipient; in-app inbox persists. No unauthorized account receives the alert.
- [ ] Verify Resident's own incident updates (under review, verified, dispatched, responding, on scene, contained, resolved, closed/rejected where valid). Confirm unrelated residents receive none.
- [ ] Assign team and request reinforcement: assigned Responders receive assignment, officials/admins receive request, requesting team receives reinforcement update; additional assigned teams receive their own incident assignment. If testing reinforcement review/decline, verify valid decision and correct pending-request behavior.
- [ ] Web: foreground and background notification shows once, inbox/unread count refreshes, and click opens the correct authorized incident; reload and check restored listener; closed/tab-background delivery works; event without an incident opens notifications.
- [ ] Resident and Responder Android: foreground inbox refresh, background and terminated-app OS notification and tap navigation; notification taps only open an incident the account may access. Check multiple devices and disabled notification permissions.
- [ ] Simulate unavailable Firebase or no registration: SOS/dispatch/status and in-app notifications continue successfully; delivery failure must not duplicate or block emergency operations.
- [ ] Confirm minimal generic lock-screen notification text and no secrets/excess incident data; inspect recipient routing and access without printing credentials.

## Release gates and deferred work

- [ ] Combine the above results in the existing QA tracker with evidence and report defects, retest outcomes, and scope. Do not mark commits QA Passed until the relevant manual checks are verified.
- Service-area bounds remain deferred to final Mapbox phase; hydrants on hold; LiveKit recording/storage/authorized playback separately gated. Do not enable or test production boundary enforcement as part of this QA run; see [Mapbox boundary checklist](mapbox_qa_and_boundary_checklist.md).

Previous live QA tracker: https://chatgpt.com/space/page_c0b6608094548191abf0e291cbfb2f2e (repository checklist is a separate snapshot; no automatic sync).
