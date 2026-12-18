# FireWatch Mapbox location picker

**Status (December 18, 2026):** Implemented for FireWatch Resident registration, profile address editing, and Resident and Guest SOS. Web parity is planned. No editable Responder picker was identified; its read-only maps remain unchanged. Full cross-client and device QA is pending.

Service bounds are deferred to the final Mapbox phase, after the other integrations are developed. Keep them disabled until the client-approved boundary and staging verification are in place.

## Scope

Use the same location-selection behavior on **Web, Resident, and Responder**, based on E-ResQ's manual report picker. Inventory editable location fields before migrating them. In the local FireWatch code reviewed, Resident had in-progress picker wiring for registration, profile, and SOS; SOS also had inline map editing. No editable Responder picker was found. Keep read-only incident, navigation, tracking, and heatmap views unchanged. Do not create new editable fields or expand anyone's incident access just for parity.

## Picker interaction

1. An editable field opens a dedicated picker surface. On Flutter this is a separate screen; on Web use a dedicated responsive picker surface with the same confirm/cancel contract. Pass the field's existing choice when reopening, if present.
2. Keep the pin fixed at the center of the map viewport. Pan or zoom the map underneath it. When the map settles, read the camera-center coordinates and look up the corresponding address. The pin is a visual overlay, not a draggable marker. No tap-to-drop shortcut.
3. Each time the Flutter picker opens, it requests the current location automatically. Search and **Use current location** both move the map under the same pin. Show immediate feedback, center on a usable fix (including an approximate one), and resolve the address separately. Show an approximate-location notice when applicable. Denied or unavailable GPS leaves search and manual panning available. A late fix must not replace a point the user picked.
4. Confirm only a settled, valid point, and never attach a stale address. Registration and profile require a resolved address. SOS can confirm coordinates while reverse geocoding is pending or unavailable; show an address only when it matches the selected point. Default framing is never a selected location.
5. **Confirm** returns the selected coordinates and address to the caller, without saving or submitting the form. **Cancel**, Back, or the equivalent Web dismissal leaves the previous value and other form fields unchanged.

## Client structure and layout

- **Flutter:** One Resident widget serves registration, profile editing, and both SOS roles. It uses an incident fire pin only in SOS, and a plain pin for address fields. The SOS mini-map uses the incident marker without allowing edits. Reuse the behavior in Responder only if it gains an editable location field.
- **Web:** Reuse one Web component across existing editable location fields. Share behavior and result semantics with Flutter, not widget code. Preserve the form draft and restore focus to its opener on dismiss.
- **Responsive layout:** Keep a flexible map, a search overlay with a bounded, scrollable suggestions list, and a safe-area-aware action panel. Adapt or scroll the controls to the space actually available when the keyboard opens, text is enlarged, or errors wrap. Keep Cancel and Confirm reachable without a layout overflow.

## SOS and service bounds

- Opening Resident or Guest SOS starts a location lookup. A usable in-area fix, even if approximate, automatically seeds the read-only mini-map pin and enables **Confirm + Send SOS** when the other submission conditions are met. There is no extra **Use This Location** step on the SOS form. The separate picker is the only editor, and its confirmation updates the draft without sending. Only the explicit SOS button submits. Preserve guest validation, repeat-tap protection, and server-confirmed receipts. The saved point should match Web and the assigned Responder.
- If neither the map nor the available location inputs can establish a confirmable point, explain the failure and use a client-approved emergency-contact fallback once configured. Do not send a guessed point.
- Use FireWatch's optional deployment settings, not E-ResQ's Manila limits. No in-app toggle. The intended policy is rectangular camera limits plus exact polygon validation by the API for SOS, including the edge. The current changes remove the Resident general-map camera clamp and the API SOS boundary check; the Resident picker and Responder still reference configured bounds. Restore and verify consistent enforcement before enabling bounds. Keep production bounds off until the measured service area is approved and staging QA passes.

## Acceptance checks

- [ ] Reopen each Resident picker and verify it requests location again without saving until Confirm. Check precise and approximate fixes, delayed results after a manual move, and Cancel preserving the draft.
- [ ] Test search, My Location, denied permission, no GPS, map failure, and rapid pan/search changes. Verify stale responses and default framing cannot become the confirmed point.
- [ ] On a small phone and narrow browser, check keyboard open/closed, large text, long errors and results, and access to both actions. No Flutter pixel overflow or clipped Web controls.
- [ ] As Resident and Guest, verify GPS can seed the SOS draft without another acceptance step. Then choose a known moved point and verify the exact coordinates on Web and for the assigned Responder. Confirming in the picker must not send.
- [ ] With bounds off, confirm no location-based rejection. With a valid synthetic polygon in staging, check camera limits and SOS acceptance inside and on the edge, rejection outside, and unchanged read-only map permissions.

## References

- E-ResQ production archive: `resident_client/lib/screens/report_submission_screen.dart` and the reusable `lib/location/` picker components in both mobile clients.
- [FireWatch Mapbox integration plan](mapbox_integration_plan.md)
- [FireWatch Mapbox QA and boundary checklist](mapbox_qa_and_boundary_checklist.md)
