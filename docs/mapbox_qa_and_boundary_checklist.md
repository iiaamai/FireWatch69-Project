# FireWatch69 Mapbox Improvements and Boundary Checklist

Source: [Live ChatGPT checklist Page](https://chatgpt.com/space/page_5e5c3da0e4fc8191be2720fb7f9250aa). This repository copy is a snapshot; changes do not sync automatically.

Service bounds are deferred to the final Mapbox phase, after the other integrations are developed. Keep them disabled until the client-approved boundary and staging verification are in place.

## Client interview and boundary

- [x] Interview the client about the FireWatch handover and intended service area.

- [ ] Record the agreed coverage and any unresolved questions from the interview.

- [ ] Measure the perimeter and save a reference map plus a GeoJSON polygon, or GPS points in perimeter order.

- [ ] Review the plotted outline with the team and obtain client approval before using it to block SOS reports.

- [ ] Confirm whether the client accepts a rectangular camera limit or also wants areas outside the exact service outline hidden.

## Verify the existing Mapbox and SOS changes

- [ ] Reload Dashboard and Fire Incident Heatmap on Web Preview with `9cb74af` or newer, without DevTools overrides. Check the basemap, pins, and heatmap.

- [ ] On Web, Resident, and Responder, check that the fire pin tip stays anchored, the outline/flame/ring use the severity color, and only active incidents pulse. Verify reduced motion and existing access rules.

- [ ] As Resident and Guest, verify precise and approximate fixes automatically pin the draft with no extra acceptance step. With GPS denied, use the separate picker; confirm that only the SOS button submits.

- [ ] Verify only one incident is saved, the receipt follows server confirmation, and the saved coordinates match the final pin on Web and for the assigned Responder.

- [ ] Record the Preview deployment, API revision, APK versions, devices, and pass/fail evidence. Keep earlier baseline passes separate from this run.

- [ ] On each picker opening, check auto-centering, manual panning, and protection against late GPS results. Verify the fire pin in SOS and plain pins in registration/profile. Test the keyboard and large text before sign-off.

## Improve outage handling

- [ ] Keep incident details and the saved location accessible on Web and Responder when the basemap fails.

- [ ] Let Resident and Guest place a pin manually when GPS is unavailable but the map works.

- [ ] If neither GPS nor the map allows location confirmation, explain the failure and show a client-approved way to contact emergency services. Never submit a guessed pin.

## Configure and verify bounds in staging

- [ ] Validate the approved boundary geometry. Use one authoritative boundary for Web, Resident, Responder, and the API.

- [ ] Keep bounds deployment-only (`MAP_BOUNDS_ENABLED` and `MAP_BOUNDS_GEOJSON`, with the existing Vite equivalents on Web). Do not add a UI toggle.

- [ ] With bounds off, verify free map navigation and no boundary-based SOS rejection. Verify that a missing or invalid boundary does not silently block SOS reports.

- [ ] With a valid test boundary on, verify camera limits on all three apps, acceptance of confirmed SOS pins inside or on the edge, and rejection outside. Check that the rest of the app still works.

- [ ] Keep production bounds off until the measured area is approved, staging QA passes, and rollout is explicitly approved.

Baseline `b732668` introduced fire markers and optional bounds. The latest changes remove server-side SOS polygon validation and the Resident general-map clamp. Restore and verify both before enabling bounds. No approved production polygon is recorded here. Live tracking and routing/ETA now exist in development; see the [consolidated QA checklist](qa_pending_checklist.md) for their current verification status.

Repository references: [Mapbox plan](mapbox_integration_plan.md), [location picker](mapbox_location_picker.md), and [backlog](backlog/backlogs.txt).
