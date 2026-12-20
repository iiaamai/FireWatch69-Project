# E-ResQ as the FireWatch69 reference

Decision recorded: December 19, 2026.

The full E-ResQ project archive is the reference for FireWatch69, not just its map picker and session handling. Adapt E-ResQ features and interaction patterns wherever they fit FireWatch. FireWatch's own requirements define the scope; a feature is not in scope simply because E-ResQ has it.

## How to decide what to adapt

- **Adapt** a feature when it serves an existing FireWatch requirement. Identify the FireWatch workflow and the roles that use it, then compare the E-ResQ behavior with what FireWatch already does.
- **Adjust** a feature when the pattern fits but the roles, permissions, data, or emergency workflow differ. Use FireWatch's rules for what guests, residents, responders, and barangay officials can see and do.
- **Defer or leave out** features that introduce a new product requirement, expand access, or depend on an unapproved policy. Record the gap separately and confirm scope before implementation.

Use [the FireWatch feature inventory](features.txt), [permissions matrix](permissions_matrix.txt), and [incident lifecycle](lifecycle.txt) when reviewing candidates. Record the source behavior, FireWatch requirement, intended changes, and QA checks for each adopted feature. Treat the archive as a reference, not a wholesale port or a source of production configuration, credentials, or data.

## Reusable UI

E-ResQ is also the reference for reusable Flutter widgets in the mobile apps and reusable React components in the web app. Review those shared building blocks before creating a new one in FireWatch. Adapt the component's structure and behavior when they fit, while preserving FireWatch's branding, permissions, and workflows. Reuse FireWatch's existing components where they already meet the requirement. Keep Flutter and React implementations native to their platforms, and align behavior across them where the workflows match.

## Already adapted

The SOS pin, the E-ResQ-style map picker, and E-ResQ-style session handling passed QA, as reported by the project owner on December 19, 2026. See the [location picker notes](mapbox_location_picker.md) and [project backlog](backlog/backlogs.txt) for implementation context. This does not mark unrelated Mapbox checks complete: map bounds remain off and deferred to the final Mapbox phase.
