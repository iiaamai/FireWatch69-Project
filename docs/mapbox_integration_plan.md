# FireWatch 69: Mapbox integration plan

**December 26-27, 2026 | Implemented early; baseline manual QA reported passed on December 12.**
LiveKit QA remains tracked separately in [the backlog](backlog/backlogs.txt).

Service bounds are deferred to the final Mapbox phase, after the other integrations are developed. Keep them disabled until the client-approved boundary and staging verification are in place.

## Web implementation status (December 12, 2026)

**The `79dc3e3` baseline checklist is checked; Preview retest of `9cb74af` remains open.**

1. Mapbox GL JS supplies a base map to all eight existing web map surfaces,
   with an approximate City of Manila starting viewport. It does not set
   a hard boundary or hide locations outside the view. Except for the three
   overlays below, these maps are view-only in this pass; location picking,
   team/center overlays, and tracking remain deferred.
2. Incident Details shows the selected report's stored GeoJSON location.
   Dashboard shows the active incidents from all API pages by default,
   excluding resolved, closed, and rejected records. Filters narrow that
   view. Mock data may use schematic positions; real API rows never do.
3. Heatmap shows the same active location data as a Mapbox density layer,
   not individual markers. Date and severity filters narrow the layer.

### Configuration

- `client/.env`: set `VITE_MAPBOX_ACCESS_TOKEN` to the authorized public
  `pk.` token for the web staging origin, then restart Vite (or rebuild the
  deployed web app). No token is configured by this change. Never put a
  secret `sk.` token in a Vite variable.
- `mobile/resident_mobile/.env` and `mobile/responder_mobile/.env`: blank
  `MAPBOX_ACCESS_TOKEN=` stays blank by default. Each app uses this entry for native maps; see the mobile section.
- The server does not call Mapbox and does not need a token. Only the web, Resident, and Responder clients have Mapbox settings.
- The matching `.env.example` files document the same blank entries. Actual
  local `.env` files are ignored by Git and were not staged.

### Verification

Focused tests cover coordinates, active status filtering, pagination and
deduplication, and the heatmap input. Targeted lint and both the normal
production build and a token-path compile with a non-live placeholder passed.
The December 12 manual checklist marks all eight base map views, Manila
framing and unrestricted panning, Details and Dashboard saved-coordinate
pins, and the active incident heatmap as passed for the initial integration.

On December 12, the staging Dashboard and Heatmap showed blank base maps
although Mapbox Streets returned HTTP 200. Forcing absolute positioning in
DevTools restored the Heatmap. Commit `9cb74af` applies that positioning to
the shared web map container so Mapbox's default relative positioning no
longer overrides it. Once Preview is serving `9cb74af` or newer, reload both
pages with no DevTools override and confirm the base map, pins and heatmap
render. A build-specific retest has not been recorded.

## Default view: City of Manila, Metro Manila, Philippines

- Use a padded **City of Manila** viewport on the first load, when there is no
  selected location. This means Manila city within Metro Manila, not the entire
  National Capital Region. Validate the viewport extents against a trusted
  geographic source before defining the shared configuration.
- Initial camera bounds are for framing only. Do **not** set a hard panning
  limit, draw an official boundary, geofence incident submission, or hide a
  valid point outside the initial view. Existing selection, recenter, and
  follow behavior may move beyond Manila.
- `client/src/data/seed/geo.js` contains a fictional Barangay 69 rectangle.
  Do not use it as the default viewport or as a service-area boundary.

## Phase 1: Web, every existing map surface

Create a shared Mapbox GL JS map component and keep the page-specific data,
layers, and controls in small adapters. Roll it through every current web
call site, not just the first incident. The current inventory is:

| Surface | Behavior to preserve or wire |
| --- | --- |
| Dashboard | Show authorized incidents and existing map layers and selections. |
| Fire Incidents → Details | Put the selected incident pin between live video and the SOS report; preserve both. |
| Incident History → Details | Show the historical incident location without modifying the record. |
| Incident History → Create Incident | Pick and confirm real coordinates, keeping form validation. |
| Track Responders | Show only the authorized incident, team locations, and existing tracking layers. |
| Evacuation Centers | Show centers and keep selection and focus behavior. |
| Evacuation Center form | Pick and confirm a center's location, preserving edit/save semantics. |
| Heatmap | Preserve the existing data filters; use an aggregate layer without inventing risk data. |

Start with the shared map shell and Dashboard/Details, then finish the rest of
the inventory before calling the web rollout complete. Audit the checkout
again before coding for any map surface added since this inventory. Preserve
valid click/pick behavior, layer selections, and legend meanings. Do not add
new geocoding, route or ETA calculations, tracking permissions, risk scoring,
or new datasets in this integration pass.

## Phase 2: Mobile base maps (Android and iOS)

**The `79dc3e3` mobile baseline checklist is checked. Installed APK revisions and device details were not recorded.**

- **Resident:** Home preview, main Map screen, and report-area preview.
- **Responder:** Map screen, incidents preview, incident detail map, and
  navigation preview. Existing incident workflows and navigation handoff remain.
- All seven surfaces use the official `mapbox_maps_flutter` SDK with a Manila
  opening view, no hard boundary, and a clear fallback without a public token.
  Dedicated map screens support gestures; inline previews do not capture them.
- **Incident pins:** Responder pins come only from currently active assignments
  returned to that user; no unassigned, cancelled, completed, or resolved pin.
  Resident shows active owned reports and active alerts referenced by that
  signed-in user's notifications. Other people's alerts remain read-only.
  Guest access is unchanged; only the current guest's own submitted report is
  eligible. No new notifications are sent by this mapping change.
- Pins use coordinates already saved on each incident. Missing or invalid
  coordinates are skipped. Older or newly filed mobile reports still use the
  report flow's configured default if that is what was saved; this does not
  verify the spot or introduce GPS capture.
- No coordinate picking, heatmap, device tracking, or routing was added.
  Navigation remains a preview, not live guidance.

Focused Dart analysis and all twelve Flutter tests passed, including the
mobile pin permission cases, invalid location handling, and LiveKit regressions.
Both Android debug APKs were built for the preceding base-map phase. iOS builds were not run on Windows.

For QA, add a public mobile `pk.` token to `MAPBOX_ACCESS_TOKEN=` in each
Flutter app's Git-ignored `.env`, then rebuild and run both apps. An optional
build-time `--dart-define=MAPBOX_ACCESS_TOKEN=...` takes precedence. The app
bundles these settings, so never use a secret `sk.` token. Leave the committed
examples blank. On devices, verify all seven views load, dedicated maps can
pan outside Manila, preview taps and scrolling still work, map attribution is
visible, and incident navigation and LiveKit still work independently.
Verify own reports, recipient alerts (no edit), unrelated alerts (no pin),
and assigned vs. unassigned/cancelled responder behavior after refresh.

## Data, access, and operations

- Preserve original GeoJSON `[longitude, latitude]` from the API. The web
  mapper currently converts it to a schematic `position`; do not reconstruct
  the real coordinates from that grid. Inspect each data source for original
  coordinates and explicitly handle missing or invalid points. Coordinate
  pickers must save actual map coordinates, not display pixels or grid values.
- Keep FireWatch's server-side permissions as the source of truth. Never
  include reporter names, contact information, or restricted tracking data
  in public Mapbox datasets, style queries, or diagnostic logs.
- Use scoped public tokens separately for web and mobile. Restrict the web
  token to approved origins where supported; use a separate mobile token since
  web URL restrictions do not apply to native SDKs. Keep secret tokens out of
  clients and Git. Confirm account ownership, staging origins, and budget before
  setup. Web billing is based on map initializations; Flutter on monthly active
  users. Avoid remounting a map for every selection, update, or polling cycle.
- Keep attribution visible and provide loading, no-location, and unavailable
  states. The rest of each screen should still work when map loading fails.

## Next iteration: incident markers, SOS locations, and optional bounds

- Web and Flutter markers use a pin outline and flame with the existing severity
  color. Active incidents pulse in the same color, unless reduced motion is
  enabled. Role visibility and heatmap aggregation do not change.
- Opening Resident or Guest SOS starts a location lookup. A usable in-area fix, even if approximate, automatically seeds the read-only mini-map pin and enables **Confirm + Send SOS** when the other submission conditions are met. There is no extra **Use This Location** step on the SOS form. The separate picker is the only editor, and its confirmation updates the draft without sending. Only the explicit SOS button submits. Preserve guest validation, repeat-tap protection, and server-confirmed receipts. The saved point should match Web and the assigned Responder.
- Both Flutter apps now load their own Git-ignored `.env` directly. Copy the corresponding `.env.example` to `.env` and configure the authorized public values before building. Do not put server secrets in bundled mobile assets.
- See [the E-ResQ-inspired location picker](mapbox_location_picker.md) for current behavior and QA.
- Set `MAP_BOUNDS_ENABLED=false` and leave `MAP_BOUNDS_GEOJSON=` blank on the API
  and both Flutter apps. Use `VITE_MAP_BOUNDS_ENABLED=false` and
  `VITE_MAP_BOUNDS_GEOJSON=` for Vite. There is no UI switch.
- Use FireWatch's optional deployment settings, not E-ResQ's Manila limits. No in-app toggle. The intended policy is rectangular camera limits plus exact polygon validation by the API for SOS, including the edge. The current changes remove the Resident general-map camera clamp and the API SOS boundary check; the Resident picker and Responder still reference configured bounds. Restore and verify consistent enforcement before enabling bounds. Keep production bounds off until the measured service area is approved and staging QA passes.
- Manual QA: verify pin anchoring, severity and reduced motion; check both SOS
  roles with precise, approximate, and denied location and a moved pin; verify
  one report and its final coordinates; then use a synthetic area to verify
  free navigation when off and camera limits, in/out/edge submissions and
  unchanged app navigation when on. Do not use real incident data for QA.

## Acceptance and approval gates

1. Confirm the Manila default framing and sanity-check known locations with
   a local reviewer; verify panning and valid selections work beyond it.
2. Verify all web surfaces, including picker round-trips, narrower layouts,
   missing coordinates, load failures, role restrictions, and no regression
   to LiveKit or the incident panel.
3. Then verify the Resident and Responder map inventory on physical devices,
   including no network, denied location permission, navigation back, and the
   absence of unauthorized pins.
4. Do not publish, enforce boundaries, expand data visibility, or add paid
   services without explicit approval.

## Official references

- [PSA: City of Manila within NCR](https://psa.gov.ph/classification/psgc/provinces/1300000000)
- [Mapbox GL JS initial bounds](https://docs.mapbox.com/mapbox-gl-js/example/initialize-with-bounding-box/)
  and [map options](https://docs.mapbox.com/mapbox-gl-js/api/map/)
- [Mapbox coordinate order](https://docs.mapbox.com/mapbox-gl-js/api/geography/)
  and [token management](https://docs.mapbox.com/accounts/guides/tokens/)
- [Flutter camera guidance](https://docs.mapbox.com/flutter/maps/guides/camera-and-animation/camera/)
- [Web billing](https://docs.mapbox.com/mapbox-gl-js/guides/pricing/) and
  [Flutter billing](https://docs.mapbox.com/flutter/maps/guides/pricing/).
