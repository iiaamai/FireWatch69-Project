import 'package:flutter/material.dart';

import '../fw_screen.dart';


import '../app.dart';
import '../constants.dart';
import '../models/models.dart';
import '../models/incident_point.dart';
import '../widgets/fw_widgets.dart';
import '../widgets/manila_map.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final GlobalKey<ManilaMapState> _mapKey = GlobalKey<ManilaMapState>();
  bool _fires = true;
  bool _teams = true;
  bool _evac = true;
  bool _resolved = false;

  @override
  Widget build(BuildContext context) {
    final state = ResponderScope.of(context);
    AssignedIncident? card = state.activeAssignment;
    if (card == null) {
      for (final i in state.incidents) {
        if (i.incidentCode == 'FW69-2026-0142') {
          card = i;
          break;
        }
      }
    }
    card ??= state.incidents.isEmpty ? null : state.incidents.first;
    final pinned = card;
    final List<IncidentMarkerData> points = state.signedIn && _fires
        ? [for (final incident in state.incidents) if (incident.currentMapPoint case final point?) (point: point, severity: incident.severity.name, active: true, responder: false)]
        : const [];
    final focus = state.signedIn && _fires ? pinned?.currentMapPoint : null;
    final livePoints = <IncidentMarkerData>[];
    IncidentPoint? myLocation;
    DateTime? myLocationUpdatedAt;
    num? myLocationAccuracy;
    for (final row in state.trackingLocations) {
      final point = incidentPointFromLocation({'type': 'Point', 'coordinates': row['coordinates']});
      if (point == null) continue;
      if (row['responderId'] == state.currentUserId) {
        myLocation = point;
        myLocationUpdatedAt = DateTime.tryParse((row['freshnessAt'] ?? row['capturedAt'] ?? row['receivedAt'])?.toString() ?? '');
        final accuracy = row['accuracyMeters'];
        myLocationAccuracy = accuracy is num && accuracy.isFinite ? accuracy : null;
      }
      if (_teams) livePoints.add((point: point, severity: 'responder', active: false, responder: true));
    }
    final fireCount = state.incidents.where((i) => _resolved || !i.status.isComplete).length;
    final locationAge = myLocationUpdatedAt == null
        ? null : DateTime.now().difference(myLocationUpdatedAt).inSeconds.clamp(0, 999999);
    final liveLocation = state.trackingConnected && locationAge != null && locationAge < 30;
    final locationSummary = [
      locationAge == null ? 'My location unavailable' : liveLocation
          ? (myLocationAccuracy ?? 0) > 35 ? 'My approximate location' : 'My location live'
          : 'My last known location',
      if (locationAge != null) '${locationAge}s ago',
      if (myLocationAccuracy != null) '±${myLocationAccuracy.round()} m',
    ].join(' · ');

    return Scaffold(
      backgroundColor: Fw69Colors.neutralBg,
      body: Stack(
        children: [
          Positioned.fill(
            child: ManilaMap(
              key: _mapKey,
              interactive: true,
              incidentMarkers: [...points, ...livePoints],
              focus: focus,
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(12.w, 8.h, 12.w, 0.h),
                  child: Material(
                    color: Fw69Colors.neutralSurface,
                    elevation: 2,
                    shadowColor: Colors.black26,
                    borderRadius: BorderRadius.circular(16.r),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(16.w, 12.h, 12.w, 12.h),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'BRGY. 69 · TONDO, MANILA',
                                  style: TextStyle(
                                    fontSize: 10.sp,
                                    letterSpacing: 0.6,
                                    fontWeight: FontWeight.w600,
                                    color: Fw69Colors.neutralTextMuted,
                                  ),
                                ),
                                SizedBox(height: 2.h),
                                Text(
                                  'Live Fire Map',
                                  style: TextStyle(
                                    fontSize: 18.sp,
                                    fontWeight: FontWeight.w800,
                                    color: Fw69Colors.neutralText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const LiveChip(),
                        ],
                      ),
                    ),
                  ),
                ),
                SizedBox(height: 8.h),
                SizedBox(
                  height: 40,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    children: [
                      _LayerChip(
                        icon: Icons.local_fire_department,
                        label: 'Fires $fireCount',
                        selected: _fires,
                        onTap: () => setState(() => _fires = !_fires),
                      ),
                      _LayerChip(
                        icon: Icons.local_shipping_outlined,
                        label: 'Teams',
                        selected: _teams,
                        onTap: () => setState(() => _teams = !_teams),
                      ),
                      _LayerChip(
                        icon: Icons.park_outlined,
                        label: 'Evac centers',
                        selected: _evac,
                        onTap: () => setState(() => _evac = !_evac),
                      ),
                      _LayerChip(
                        label: 'Resolved',
                        selected: _resolved,
                        onTap: () => setState(() => _resolved = !_resolved),
                      ),
                    ],
                  ),
                ),
                if (state.signedIn && _teams)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: DecoratedBox(
                        decoration: BoxDecoration(color: Fw69Colors.neutralSurface, borderRadius: BorderRadius.circular(10), boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 4)]),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                locationSummary,
                                style: TextStyle(fontSize: 11.sp, color: Fw69Colors.neutralTextMuted),
                              ),
                              SizedBox(height: 3.h),
                              Text(
                                state.trackingConnected
                                    ? 'Tracking connected'
                                    : 'Live connection unavailable. Checking for updates.',
                                style: TextStyle(fontSize: 10.sp, color: Fw69Colors.neutralTextMuted),
                              ),
                              Text(
                                'During an active assignment, command and the report owner can see your shared location.',
                                style: TextStyle(fontSize: 10.sp, color: Fw69Colors.neutralTextMuted),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                const Spacer(),
                Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: EdgeInsets.only(right: 12.w, bottom: 8.h.h),
                    child: Column(
                      children: [
                        Material(
                          color: Fw69Colors.neutralSurface,
                          elevation: 2,
                          borderRadius: BorderRadius.circular(12.r),
                          child: Column(
                            children: [
                              _MapIconButton(icon: Icons.add, onPressed: () {}, label: 'Zoom in'),
                              SizedBox(width: 44, child: Divider(height: 1.h)),
                              _MapIconButton(icon: Icons.remove, onPressed: () {}, label: 'Zoom out'),
                            ],
                          ),
                        ),
                        SizedBox(height: 8.h),
                        Material(
                          color: Fw69Colors.neutralSurface,
                          elevation: 2,
                          borderRadius: BorderRadius.circular(12.r),
                          child: _MapIconButton(icon: Icons.my_location, onPressed: myLocation == null ? null : () => _mapKey.currentState?.focusPoint(myLocation!), label: 'My location'),
                        ),
                      ],
                    ),
                  ),
                ),
                if (pinned != null)
                  Padding(
                    padding: EdgeInsets.fromLTRB(12.w, 0.h, 12.w, 12.h),
                    child: IncidentCard(
                      incident: pinned,
                      onOpen: () => state.openIncident(pinned.id),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LayerChip extends StatelessWidget {
  const _LayerChip({
    this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData? icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(right: 8.w),
      child: Material(
        color: selected ? Fw69Colors.neutralText : Fw69Colors.neutralSurface,
        elevation: 1,
        borderRadius: BorderRadius.circular(20.r),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20.r),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 8.h),
            child: Row(
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 16, color: selected ? Colors.white : Fw69Colors.neutralTextMuted),
                  SizedBox(width: 6.w),
                ],
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13.sp,
                    fontWeight: FontWeight.w600,
                    color: selected ? Colors.white : Fw69Colors.neutralTextMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MapIconButton extends StatelessWidget {
  const _MapIconButton({required this.icon, required this.onPressed, required this.label});

  final IconData icon;
  final VoidCallback? onPressed;
  final String label;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 44,
      height: 44,
      child: IconButton(
        onPressed: onPressed,
        icon: Icon(icon, color: Fw69Colors.neutralText, size: 22),
        tooltip: label,
      ),
    );
  }
}
