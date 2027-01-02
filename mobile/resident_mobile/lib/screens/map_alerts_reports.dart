import 'dart:async';
import 'package:firewatch_ui/response_route.dart';

import 'package:flutter/material.dart';

import '../fw_screen.dart';

import '../constants.dart';
import '../models/models.dart';
import '../models/incident_point.dart';
import '../state/resident_app_state.dart';
import '../widgets/fw_widgets.dart';
import '../widgets/manila_map.dart';
import '../widgets/incident_marker.dart' show incidentMarkerColor;

class MapScreen extends StatefulWidget {
  const MapScreen({super.key, this.focusId});

  final String? focusId;

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  bool _fires = true;
  bool _evac = true;
  String? _selectedIncidentId;
  String? _selectedEvacId;

  @override
  void initState() {
    super.initState();
    _selectedIncidentId = widget.focusId;
  }

  @override
  void didUpdateWidget(MapScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.focusId != oldWidget.focusId) {
      _selectedIncidentId = widget.focusId;
      if (widget.focusId != null) _selectedEvacId = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = ResidentScope.of(context);
    return _VerifiedMapBody(
      app: app,
      fires: _fires,
      evac: _evac,
      selectedIncidentId: _selectedIncidentId,
      selectedEvacId: _selectedEvacId,
      onFiresChanged: (v) => setState(() => _fires = v),
      onEvacChanged: (v) => setState(() => _evac = v),
      onSelectIncident: (id) => setState(() {
        _selectedIncidentId = id;
        _selectedEvacId = null;
      }),
      onClearIncident: () => setState(() => _selectedIncidentId = null),
      onSelectEvac: (id) => setState(() {
        _selectedEvacId = id;
        _selectedIncidentId = null;
      }),
      onClearEvac: () => setState(() => _selectedEvacId = null),
    );
  }
}

class _VerifiedMapBody extends StatelessWidget {
  const _VerifiedMapBody({
    required this.app,
    required this.fires,
    required this.evac,
    required this.selectedIncidentId,
    required this.selectedEvacId,
    required this.onFiresChanged,
    required this.onEvacChanged,
    required this.onSelectIncident,
    required this.onClearIncident,
    required this.onSelectEvac,
    required this.onClearEvac,
  });

  final ResidentAppState app;
  final bool fires;
  final bool evac;
  final String? selectedIncidentId;
  final String? selectedEvacId;
  final ValueChanged<bool> onFiresChanged;
  final ValueChanged<bool> onEvacChanged;
  final ValueChanged<String> onSelectIncident;
  final VoidCallback onClearIncident;
  final ValueChanged<String> onSelectEvac;
  final VoidCallback onClearEvac;

  List<EvacCenter> _nearestEvac() {
    return app.evacCenters
        .where((c) => c.availability != EvacAvailability.full)
        .toList()
      ..sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
  }

  @override
  Widget build(BuildContext context) {
    final incidents = app.mapIncidents;
    final selectedIncident = incidents
        .where((i) => i.id == selectedIncidentId)
        .firstOrNull;
    final selectedEvac = app.evacCenters
        .where((c) => c.id == selectedEvacId)
        .firstOrNull;
    final nearest = _nearestEvac();
    final showFireSheet = selectedIncident != null && fires;
    final showEvacExpanded = selectedEvac != null && evac;
    final showEvacTeaser = evac && !showFireSheet && !showEvacExpanded;

    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: ManilaMap(
            interactive: true,
            incidentMarkers: fires
                ? [
                    for (final incident in app.mapIncidents)
                      if (incident.mapPoint case final point?)
                        (
                          point: point,
                          severity: incident.severity.name,
                          active: incident.status.isActive,
                          responder: false,
                        ),
                  ]
                : const [],
            focus: fires ? selectedIncident?.mapPoint : null,
            onIncidentTap: (point) {
              final incident = incidents
                  .where((i) => i.mapPoint == point)
                  .firstOrNull;
              if (fires && incident != null) onSelectIncident(incident.id);
            },
          ),
        ),
        SafeArea(
          child: Column(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(12.w, 8.h, 12.w, 0),
                child: Material(
                  color: Fw69Colors.neutralSurface,
                  elevation: 2,
                  shadowColor: Colors.black26,
                  borderRadius: BorderRadius.circular(16.r),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(16.w, 12.h, 12.w, 12.h),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Fire map',
                                    style: TextStyle(
                                      fontSize: 18.sp,
                                      fontWeight: FontWeight.w800,
                                      color: Fw69Colors.neutralText,
                                    ),
                                  ),
                                  SizedBox(height: 2.h),
                                  Text(
                                    'BRGY. 69 · TONDO, MANILA',
                                    style: TextStyle(
                                      fontSize: 10.sp,
                                      letterSpacing: 0.6,
                                      fontWeight: FontWeight.w600,
                                      color: Fw69Colors.neutralTextMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            _MapSosPill(
                              onPressed: () =>
                                  app.navigate(const AppRoute.report()),
                            ),
                          ],
                        ),
                        SizedBox(height: 10.h),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              _MapLayerChip(
                                icon: Icons.local_fire_department,
                                label: 'Fires ${incidents.length}',
                                selected: fires,
                                onTap: () => onFiresChanged(!fires),
                              ),
                              _MapLayerChip(
                                icon: Icons.holiday_village_outlined,
                                label: 'Evacuation ${app.evacCenters.length}',
                                selected: evac,
                                onTap: () => onEvacChanged(!evac),
                              ),
                            ],
                          ),
                        ),
                        if (fires) ...[
                          SizedBox(height: 8.h),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: const [
                                _MapSeverityKey(
                                  severity: 'critical',
                                  label: 'Critical',
                                ),
                                _MapSeverityKey(
                                  severity: 'high',
                                  label: 'High',
                                ),
                                _MapSeverityKey(
                                  severity: 'medium',
                                  label: 'Medium',
                                ),
                                _MapSeverityKey(severity: 'low', label: 'Low'),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              const Spacer(),
              if (showFireSheet || showEvacExpanded || showEvacTeaser)
                Padding(
                  padding: EdgeInsets.fromLTRB(12.w, 0, 12.w, 12.h),
                  child: Material(
                    color: Fw69Colors.neutralSurface,
                    elevation: 3,
                    shadowColor: Colors.black26,
                    borderRadius: BorderRadius.circular(16.r),
                    child: Padding(
                      padding: EdgeInsets.all(16.w),
                      child: showFireSheet
                          ? _MapFireSheet(
                              incident: selectedIncident,
                              onClose: onClearIncident,
                              onViewDetails: () => app.navigate(
                                AppRoute.detail(selectedIncident.id),
                              ),
                            )
                          : showEvacExpanded
                          ? _MapEvacExpandedSheet(
                              center: selectedEvac,
                              onClose: onClearEvac,
                              onRoute: () {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'This isn\'t available yet. Please try again later.',
                                    ),
                                    duration: Duration(seconds: 10),
                                  ),
                                );
                              },
                            )
                          : _MapEvacTeaser(
                              nearest: nearest.isEmpty ? null : nearest.first,
                              onTap: nearest.isEmpty
                                  ? null
                                  : () => onSelectEvac(nearest.first.id),
                            ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MapSeverityKey extends StatelessWidget {
  const _MapSeverityKey({required this.severity, required this.label});

  final String severity;
  final String label;

  @override
  Widget build(BuildContext context) {
    final color = Color(incidentMarkerColor(severity));
    return Padding(
      padding: EdgeInsets.only(right: 12.w),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 18.w,
            height: 20.h,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(Icons.location_on_outlined, color: color, size: 20.sp),
                Icon(Icons.local_fire_department, color: color, size: 8.sp),
              ],
            ),
          ),
          SizedBox(width: 3.w),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.sp,
              color: Fw69Colors.neutralTextMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _MapSosPill extends StatelessWidget {
  const _MapSosPill({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Fw69Colors.primary,
      borderRadius: BorderRadius.circular(99.r),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.videocam,
                size: 18.sp,
                color: Fw69Colors.neutralOnDark,
              ),
              SizedBox(width: 4.w),
              Text(
                'SOS',
                style: TextStyle(
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w800,
                  color: Fw69Colors.neutralOnDark,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MapLayerChip extends StatelessWidget {
  const _MapLayerChip({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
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
                Icon(
                  icon,
                  size: 16.sp,
                  color: selected
                      ? Fw69Colors.neutralOnDark
                      : Fw69Colors.neutralTextMuted,
                ),
                SizedBox(width: 6.w),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13.sp,
                    fontWeight: FontWeight.w600,
                    color: selected
                        ? Fw69Colors.neutralOnDark
                        : Fw69Colors.neutralTextMuted,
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

class _MapEvacTeaser extends StatelessWidget {
  const _MapEvacTeaser({required this.nearest, required this.onTap});

  final EvacCenter? nearest;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12.r),
      child: Row(
        children: [
          Container(
            width: 44.w,
            height: 44.h,
            decoration: BoxDecoration(
              color: Fw69Colors.teamAvailableBg,
              borderRadius: BorderRadius.circular(10.r),
            ),
            child: Icon(
              Icons.holiday_village_outlined,
              color: Fw69Colors.teamAvailableText,
              size: 24.sp,
            ),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Nearest evacuation center',
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: Fw69Colors.neutralTextMuted,
                  ),
                ),
                SizedBox(height: 2.h),
                Text(
                  nearest == null
                      ? 'None listed'
                      : '${nearest!.name} · ${nearest!.distanceKm} km',
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          Icon(
            Icons.chevron_right,
            color: Fw69Colors.neutralTextMuted,
            size: 22.sp,
          ),
        ],
      ),
    );
  }
}

(Color, IconData) _evacAvailabilityPresentation(EvacAvailability availability) {
  return switch (availability) {
    EvacAvailability.available => (
      Fw69Colors.teamAvailableText,
      Icons.check_circle_outline,
    ),
    EvacAvailability.limited => (
      Fw69Colors.alertMediumText,
      Icons.groups_outlined,
    ),
    EvacAvailability.full => (Fw69Colors.alertCriticalText, Icons.block),
    EvacAvailability.closed => (
      Fw69Colors.teamUnavailableText,
      Icons.pause_circle_outline,
    ),
  };
}

class _MapEvacExpandedSheet extends StatelessWidget {
  const _MapEvacExpandedSheet({
    required this.center,
    required this.onClose,
    required this.onRoute,
  });

  final EvacCenter center;
  final VoidCallback onClose;
  final VoidCallback onRoute;

  int get _spacesLeft {
    final occ = center.occupancy ?? 0;
    return (center.capacity - occ).clamp(0, center.capacity);
  }

  @override
  Widget build(BuildContext context) {
    final (statusColor, statusIcon) = _evacAvailabilityPresentation(
      center.availability,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Icon(
              Icons.holiday_village_outlined,
              size: 16.sp,
              color: Fw69Colors.teamAvailableText,
            ),
            SizedBox(width: 6.w),
            Text(
              'Evacuation center',
              style: TextStyle(
                fontSize: 12.sp,
                fontWeight: FontWeight.w600,
                color: Fw69Colors.teamAvailableText,
              ),
            ),
            const Spacer(),
            IconButton(
              onPressed: onClose,
              icon: const Icon(Icons.close),
              style: IconButton.styleFrom(
                backgroundColor: Fw69Colors.neutralBg,
                foregroundColor: Fw69Colors.neutralTextMuted,
                minimumSize: Size(32.w, 32.h),
                padding: EdgeInsets.zero,
              ),
            ),
          ],
        ),
        SizedBox(height: 8.h),
        Text(
          center.name,
          style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.w800),
        ),
        SizedBox(height: 4.h),
        Text(
          center.addressText,
          style: TextStyle(fontSize: 13.sp, color: Fw69Colors.neutralTextMuted),
        ),
        SizedBox(height: 16.h),
        Row(
          children: [
            Expanded(
              child: _MapEvacStat(
                label: 'Status',
                value: center.statusLabel,
                valueColor: statusColor,
                icon: statusIcon,
              ),
            ),
            Expanded(
              child: _MapEvacStat(
                label: 'Capacity',
                value: '$_spacesLeft spaces left',
              ),
            ),
            Expanded(
              child: _MapEvacStat(
                label: 'Distance',
                value: '${center.distanceKm} km · ${center.walkMin} min',
              ),
            ),
          ],
        ),
        SizedBox(height: 16.h),
        FilledButton.icon(
          onPressed: onRoute,
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF16A34A),
            foregroundColor: Fw69Colors.neutralOnDark,
            minimumSize: Size.fromHeight(48.h),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(99.r),
            ),
          ),
          icon: Icon(Icons.near_me, size: 20.sp),
          label: Text(
            'Route to evacuation center',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.sp),
          ),
        ),
      ],
    );
  }
}

class _MapEvacStat extends StatelessWidget {
  const _MapEvacStat({
    required this.label,
    required this.value,
    this.valueColor,
    this.icon,
  });

  final String label;
  final String value;
  final Color? valueColor;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 11.sp, color: Fw69Colors.neutralTextMuted),
        ),
        SizedBox(height: 4.h),
        Row(
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 16.sp,
                color: valueColor ?? Fw69Colors.neutralText,
              ),
              SizedBox(width: 4.w),
            ],
            Flexible(
              child: Text(
                value,
                style: TextStyle(
                  fontSize: 12.sp,
                  fontWeight: FontWeight.w700,
                  color: valueColor ?? Fw69Colors.neutralText,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _MapFireSheet extends StatelessWidget {
  const _MapFireSheet({
    required this.incident,
    required this.onClose,
    required this.onViewDetails,
  });

  final Incident incident;
  final VoidCallback onClose;
  final VoidCallback onViewDetails;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Icon(
              Icons.local_fire_department,
              size: 16.sp,
              color: Fw69Colors.alertCriticalText,
            ),
            SizedBox(width: 6.w),
            Text(
              'Fire incident',
              style: TextStyle(
                fontSize: 12.sp,
                fontWeight: FontWeight.w600,
                color: Fw69Colors.alertCriticalText,
              ),
            ),
            const Spacer(),
            IconButton(
              onPressed: onClose,
              icon: const Icon(Icons.close),
              style: IconButton.styleFrom(
                backgroundColor: Fw69Colors.neutralBg,
                foregroundColor: Fw69Colors.neutralTextMuted,
                minimumSize: Size(32.w, 32.h),
                padding: EdgeInsets.zero,
              ),
            ),
          ],
        ),
        SizedBox(height: 8.h),
        Text(
          '#${incident.incidentCode}',
          style: TextStyle(fontSize: 12.sp, color: Fw69Colors.neutralTextMuted),
        ),
        SizedBox(height: 2.h),
        Text(
          incident.addressText,
          style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w800),
        ),
        SizedBox(height: 10.h),
        Wrap(
          spacing: 8.w,
          runSpacing: 6.h,
          children: [
            SeverityChip(severity: incident.severity),
            StatusChip(status: incident.status),
          ],
        ),
        SizedBox(height: 16.h),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Fw69Colors.neutralActive,
            minimumSize: Size.fromHeight(48.h),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(99.r),
            ),
          ),
          onPressed: onViewDetails,
          child: Text(
            'View details',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.sp),
          ),
        ),
      ],
    );
  }
}

class AlertsScreen extends StatefulWidget {
  const AlertsScreen({super.key});

  @override
  State<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends State<AlertsScreen> {
  Severity? _filter;

  Future<void> _onRefresh() async {
    await ResidentScope.of(context).refreshAlertsFeed();
  }

  @override
  Widget build(BuildContext context) {
    final app = ResidentScope.of(context);
    final active = app.activeNearby;
    final items = _filter == null
        ? active
        : active.where((i) => i.severity == _filter).toList();

    return RefreshIndicator(
      onRefresh: _onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, fw69NavClearance),
        children: [
          if (app.isVerified) ...[
            Text('Notifications', style: TextStyle(fontSize: 17.sp, fontWeight: FontWeight.w800)),
            SizedBox(height: 8.h),
            if (app.inboxNotifications.isEmpty)
              const Padding(padding: EdgeInsets.only(bottom: 12), child: Text('No notifications yet.'))
            else
              ...app.inboxNotifications.map((note) => Card(
                child: ListTile(
                  title: Text(note['title'] as String? ?? 'FireWatch update'),
                  subtitle: Text(note['body'] as String? ?? ''),
                  trailing: note['readAt'] == null ? const Icon(Icons.circle, size: 8) : null,
                  onTap: () => app.openNotification(note),
                ),
              )),
            SizedBox(height: 16.h),
            Text('Active fires', style: TextStyle(fontSize: 17.sp, fontWeight: FontWeight.w800)),
            SizedBox(height: 8.h),
          ],
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _AlertsFilterChip(
                  label: 'All ${active.length}',
                  selected: _filter == null,
                  onTap: () => setState(() => _filter = null),
                  filled: true,
                ),
                for (final severity in Severity.values)
                  if (active.any((incident) => incident.severity == severity))
                    _AlertsFilterChip(
                      label:
                          '${severity.label} ${active.where((incident) => incident.severity == severity).length}',
                      selected: _filter == severity,
                      onTap: () => setState(() => _filter = severity),
                      severity: severity,
                    ),
              ],
            ),
          ),
          SizedBox(height: 12.h),
          if (items.isEmpty)
            Padding(
              padding: EdgeInsets.symmetric(vertical: 40.h),
              child: Center(child: Text('No fires match this filter.')),
            )
          else
            ...items.map((i) => _AlertsIncidentCard(incident: i)),
        ],
      ),
    );
  }
}

class _AlertsFilterChip extends StatelessWidget {
  const _AlertsFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.filled = false,
    this.severity,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool filled;
  final Severity? severity;

  @override
  Widget build(BuildContext context) {
    final isDark = filled && selected;
    final (border, foreground, background) = switch (severity) {
      Severity.critical => (
        Fw69Colors.alertCriticalBorder,
        Fw69Colors.alertCriticalText,
        Fw69Colors.alertCriticalBg,
      ),
      Severity.high => (
        Fw69Colors.alertHighBorder,
        Fw69Colors.alertHighText,
        Fw69Colors.alertHighBg,
      ),
      Severity.medium => (
        Fw69Colors.alertMediumBorder,
        Fw69Colors.alertMediumText,
        Fw69Colors.alertMediumBg,
      ),
      Severity.low => (
        Fw69Colors.alertLowBorder,
        Fw69Colors.alertLowText,
        Fw69Colors.alertLowBg,
      ),
      null => (
        Fw69Colors.neutralBorder,
        Fw69Colors.neutralTextMuted,
        Fw69Colors.neutralSurface,
      ),
    };

    return Padding(
      padding: EdgeInsets.only(right: 8.w),
      child: Material(
        color: isDark
            ? Fw69Colors.neutralText
            : (selected ? background : Fw69Colors.neutralSurface),
        elevation: isDark ? 1 : 0,
        borderRadius: BorderRadius.circular(20.r),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20.r),
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 8.h),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20.r),
              border: isDark
                  ? null
                  : Border.all(color: selected ? foreground : border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (severity != null) ...[
                  Icon(
                    _severityFilterIcon(severity!),
                    size: 16.sp,
                    color: isDark ? Fw69Colors.neutralOnDark : foreground,
                  ),
                  SizedBox(width: 6.w),
                ],
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13.sp,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? Fw69Colors.neutralOnDark
                        : (selected ? foreground : Fw69Colors.neutralTextMuted),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  IconData _severityFilterIcon(Severity value) => switch (value) {
    Severity.critical => Icons.local_fire_department,
    Severity.high => Icons.warning_amber_rounded,
    Severity.medium => Icons.info_outline,
    Severity.low => Icons.info_outline,
  };
}

class _AlertsIncidentCard extends StatelessWidget {
  const _AlertsIncidentCard({required this.incident});

  final Incident incident;

  @override
  Widget build(BuildContext context) {
    final app = ResidentScope.of(context);

    return Padding(
      padding: EdgeInsets.only(bottom: 12.h),
      child: Material(
        color: Fw69Colors.neutralSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16.r),
          side: const BorderSide(color: Fw69Colors.neutralBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 12.h),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          incident.addressText,
                          style: TextStyle(
                            fontSize: 15.sp,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      SeverityChip(severity: incident.severity),
                    ],
                  ),
                  SizedBox(height: 6.h),
                  Text(
                    '${incident.incidentCode} · ${incident.distanceKm} km away',
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: Fw69Colors.neutralTextMuted,
                    ),
                  ),
                  SizedBox(height: 10.h),
                  HomeAlertStatusChip(status: incident.status),
                  SizedBox(height: 10.h),
                  Row(
                    children: [
                      Icon(
                        Icons.schedule,
                        size: 14.sp,
                        color: Fw69Colors.neutralTextMuted,
                      ),
                      SizedBox(width: 4.w),
                      Text(
                        'Reported ${incident.reportedAgo}',
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: Fw69Colors.neutralTextMuted,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 4.h),
                  Row(
                    children: [
                      Icon(
                        Icons.update,
                        size: 14.sp,
                        color: Fw69Colors.neutralTextMuted,
                      ),
                      SizedBox(width: 4.w),
                      Text(
                        'Updated ${incident.lastUpdateLabel}',
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: Fw69Colors.neutralTextMuted,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: Fw69Colors.neutralBorder),
            IntrinsicHeight(
              child: Row(
                children: [
                  Expanded(
                    child: TextButton.icon(
                      onPressed: () =>
                          app.goTab(AppRoute.map(focusId: incident.id)),
                      icon: Icon(Icons.map_outlined, size: 18.sp),
                      label: Text(
                        'Open on map',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                  const VerticalDivider(
                    width: 1,
                    color: Fw69Colors.neutralBorder,
                  ),
                  Expanded(
                    child: TextButton(
                      onPressed: () =>
                          app.navigate(AppRoute.detail(incident.id)),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'View details',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          Icon(Icons.chevron_right, size: 20.sp),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class MyReportsScreen extends StatefulWidget {
  const MyReportsScreen({super.key});

  @override
  State<MyReportsScreen> createState() => _MyReportsScreenState();
}

class _MyReportsScreenState extends State<MyReportsScreen> {
  int _tab = 0;

  static bool _isPending(Incident i) =>
      i.status.stageIndex <= 1 && i.status.isActive;

  static bool _isActive(Incident i) =>
      i.status.stageIndex >= 2 && i.status.isActive;

  static bool _isRecent(Incident i) => !i.status.isActive;

  bool _match(Incident i) {
    return switch (_tab) {
      1 => _isPending(i),
      2 => _isActive(i),
      3 => _isRecent(i),
      _ => true,
    };
  }

  int _countForTab(int tab, List<Incident> reports) {
    return switch (tab) {
      1 => reports.where(_isPending).length,
      2 => reports.where(_isActive).length,
      3 => reports.where(_isRecent).length,
      _ => reports.length,
    };
  }

  @override
  Widget build(BuildContext context) {
    final app = ResidentScope.of(context);
    final reports = app.myReports;
    final items = reports.where(_match).toList();
    const labels = ['All', 'Pending', 'Active', 'Recent'];

    return ListView(
      padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, fw69NavClearance),
      children: [
        _MyReportsSegmentBar(
          selected: _tab,
          labels: labels,
          counts: List.generate(labels.length, (i) => _countForTab(i, reports)),
          onSelected: (i) => setState(() => _tab = i),
        ),
        SizedBox(height: 16.h),
        if (items.isEmpty)
          Padding(
            padding: EdgeInsets.symmetric(vertical: 40.h),
            child: Center(child: Text('Nothing here.')),
          )
        else
          ...items.map(
            (i) => _MyReportCard(
              incident: i,
              onTap: () => app.navigate(AppRoute.detail(i.id)),
            ),
          ),
      ],
    );
  }
}

class _MyReportsSegmentBar extends StatelessWidget {
  const _MyReportsSegmentBar({
    required this.selected,
    required this.labels,
    required this.counts,
    required this.onSelected,
  });

  final int selected;
  final List<String> labels;
  final List<int> counts;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(4.w),
      decoration: BoxDecoration(
        color: Fw69Colors.neutralBg,
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 2.w),
                child: Material(
                  color: selected == i
                      ? Fw69Colors.neutralSurface
                      : Colors.transparent,
                  elevation: selected == i ? 1 : 0,
                  shadowColor: Colors.black12,
                  borderRadius: BorderRadius.circular(8.r),
                  child: InkWell(
                    onTap: () => onSelected(i),
                    borderRadius: BorderRadius.circular(8.r),
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 8.h),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '${labels[i]} ${counts[i]}',
                          style: TextStyle(
                            fontSize: 11.sp,
                            fontWeight: FontWeight.w600,
                            color: selected == i
                                ? Fw69Colors.neutralText
                                : Fw69Colors.neutralTextMuted,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MyReportCard extends StatelessWidget {
  const _MyReportCard({required this.incident, required this.onTap});

  final Incident incident;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: 12.h),
      child: Material(
        color: Fw69Colors.neutralSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16.r),
          side: const BorderSide(color: Fw69Colors.neutralBorder),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.all(16.w),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '#${incident.incidentCode}',
                              style: TextStyle(
                                fontSize: 13.sp,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          MyReportStatusChip(status: incident.status),
                        ],
                      ),
                      SizedBox(height: 10.h),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.place_outlined,
                            size: 16.sp,
                            color: Fw69Colors.neutralTextMuted,
                          ),
                          SizedBox(width: 6.w),
                          Expanded(
                            child: Text(
                              incident.addressText,
                              style: TextStyle(
                                fontSize: 15.sp,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 8.h),
                      Row(
                        children: [
                          Icon(
                            Icons.calendar_today_outlined,
                            size: 14.sp,
                            color: Fw69Colors.neutralTextMuted,
                          ),
                          SizedBox(width: 6.w),
                          Text(
                            '${incident.reportedDateLabel} · ${incident.reportedAtLabel}',
                            style: TextStyle(
                              fontSize: 12.sp,
                              color: Fw69Colors.neutralTextMuted,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 12.h),
                      SeverityChip(severity: incident.severity),
                    ],
                  ),
                ),
                SizedBox(width: 8.w),
                Padding(
                  padding: EdgeInsets.only(top: 40.h),
                  child: Icon(
                    Icons.chevron_right,
                    size: 22.sp,
                    color: Fw69Colors.neutralTextMuted,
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

class GuestMyReportScreen extends StatelessWidget {
  const GuestMyReportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = ResidentScope.of(context);
    final mine = app.myIncident;
    if (mine != null) {
      return IncidentDetailScreen(id: mine.id, embedded: true);
    }
    return Padding(
      padding: EdgeInsets.fromLTRB(20.w, 24.h, 20.w, fw69NavClearance),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: 48.h),
          Center(
            child: Column(
              children: [
                Container(
                  width: 72.w,
                  height: 72.w,
                  decoration: BoxDecoration(
                    color: Fw69Colors.neutralBg,
                    borderRadius: BorderRadius.circular(16.r),
                    border: Border.all(color: Fw69Colors.neutralBorder),
                  ),
                  child: Icon(
                    Icons.assignment_outlined,
                    size: 36.sp,
                    color: Fw69Colors.neutralTextMuted,
                  ),
                ),
                SizedBox(height: 20.h),
                Text(
                  'No fire reported yet',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 18.sp,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 10.h),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12.w),
                  child: Text(
                    'When you report a fire, you can follow its progress and track the response team here.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14.sp,
                      color: Fw69Colors.neutralTextMuted,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Spacer(),
          SosButton(onPressed: () => app.navigate(const AppRoute.report())),
        ],
      ),
    );
  }
}

class IncidentDetailScreen extends StatelessWidget {
  const IncidentDetailScreen({
    super.key,
    required this.id,
    this.embedded = false,
  });

  final String id;
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final app = ResidentScope.of(context);
    final incident = app.getIncident(id);
    if (incident == null) {
      return Column(
        children: [
          if (!embedded)
            _IncidentDetailHeader(
              title: 'Fire incident',
              subtitle: null,
              onBack: app.back,
            ),
          Expanded(child: Center(child: Text('Incident not found'))),
        ],
      );
    }

    final canTrack = app.canTrackOwnedIncident(incident.id);
    final guestLocked =
        app.isGuest &&
        !incident.isMine &&
        incident.team != null &&
        incident.status.isActive;
    final subtitle = incident.isMine
        ? 'Your report'
        : '${incident.distanceKm} km from you';

    return ListView(
      padding: EdgeInsets.only(bottom: embedded ? 16.h : fw69NavClearance),
      children: [
        if (!embedded)
          _IncidentDetailHeader(
            title: 'Fire Incident #${incident.incidentCode}',
            subtitle: subtitle,
            onBack: app.back,
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(16.w, embedded ? 12.h : 0, 16.w, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _IncidentStatusHero(incident: incident),
              SizedBox(height: 12.h),
              _IncidentTeamCard(incident: incident),
              if (incident.reinforcement != null) ...[
                SizedBox(height: 12.h),
                _IncidentReinforcementCard(
                  reinforcement: incident.reinforcement!,
                ),
              ],
              if (canTrack) ...[
                SizedBox(height: 12.h),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Fw69Colors.neutralActive,
                    minimumSize: Size.fromHeight(48.h),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                  ),
                  onPressed: () => app.navigate(AppRoute.tracking(incident.id)),
                  icon: Icon(Icons.near_me, size: 20.sp),
                  label: Text(
                    'Track response team',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
              if (guestLocked) ...[
                SizedBox(height: 12.h),
                Text(
                  'Team tracking is available for fires you report.',
                  style: TextStyle(
                    fontSize: 13.sp,
                    color: Fw69Colors.neutralTextMuted,
                  ),
                ),
              ],
              SizedBox(height: 20.h),
              _IncidentProgressTimeline(incident: incident),
              SizedBox(height: 20.h),
              _IncidentLiveVideoBlock(incident: incident),
              SizedBox(height: 20.h),
              _IncidentInfoCard(incident: incident),
              SizedBox(height: 16.h),
              Text(
                'Some responder details are withheld to protect field operations. Updates arrive automatically — no need to refresh.',
                style: TextStyle(
                  fontSize: 12.sp,
                  color: Fw69Colors.neutralTextMuted,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _IncidentDetailHeader extends StatelessWidget {
  const _IncidentDetailHeader({
    required this.title,
    required this.subtitle,
    required this.onBack,
  });

  final String title;
  final String? subtitle;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Fw69Colors.neutralSurface,
      child: Padding(
        padding: EdgeInsets.fromLTRB(12.w, 8.h, 16.w, 12.h),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconButton(
              onPressed: onBack,
              icon: const Icon(Icons.arrow_back),
              style: IconButton.styleFrom(
                backgroundColor: Fw69Colors.neutralSurface,
                foregroundColor: Fw69Colors.neutralText,
                side: const BorderSide(color: Fw69Colors.neutralBorder),
              ),
            ),
            SizedBox(width: 8.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (subtitle != null) ...[
                    SizedBox(height: 2.h),
                    Text(
                      subtitle!,
                      style: TextStyle(
                        fontSize: 13.sp,
                        color: Fw69Colors.neutralTextMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IncidentStatusHero extends StatelessWidget {
  const _IncidentStatusHero({required this.incident});

  final Incident incident;

  @override
  Widget build(BuildContext context) {
    final active = incident.status.isActive;
    final resolved = incident.status == IncidentStatus.resolved;
    final onDark = active
        ? Fw69Colors.neutralOnDark
        : resolved
        ? Fw69Colors.teamAvailableText
        : Fw69Colors.neutralText;
    final muted = active
        ? Fw69Colors.neutralOnDark.withValues(alpha: 0.75)
        : resolved
        ? Fw69Colors.teamAvailableText.withValues(alpha: 0.85)
        : Fw69Colors.neutralTextMuted;
    final statusMessage = _heroStatusMessage(incident);
    final dividerColor = active
        ? Fw69Colors.neutralOnDark.withValues(alpha: 0.2)
        : resolved
        ? Fw69Colors.teamAvailableBorder
        : Fw69Colors.neutralBorder;

    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: active
            ? Fw69Colors.neutralActive
            : resolved
            ? Fw69Colors.teamAvailableBg
            : Fw69Colors.neutralBg,
        borderRadius: BorderRadius.circular(16.r),
        border: active
            ? null
            : Border.all(
                color: resolved
                    ? Fw69Colors.teamAvailableBorder
                    : Fw69Colors.neutralBorder,
              ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Current status',
            style: TextStyle(fontSize: 12.sp, color: muted),
          ),
          SizedBox(height: 8.h),
          Row(
            children: [
              Icon(
                resolved
                    ? Icons.check_circle
                    : active
                    ? homeAlertStatusIcon(incident.status)
                    : _detailStatusIcon(incident.status),
                color: resolved
                    ? Fw69Colors.teamAvailableText
                    : Fw69Colors.primary,
                size: 28.sp,
              ),
              SizedBox(width: 8.w),
              Text(
                homeStatusLabel(incident.status),
                style: TextStyle(
                  fontSize: 24.sp,
                  fontWeight: FontWeight.w800,
                  color: onDark,
                ),
              ),
            ],
          ),
          SizedBox(height: 8.h),
          Text(
            statusMessage,
            style: TextStyle(fontSize: 14.sp, color: onDark, height: 1.35),
          ),
          SizedBox(height: 6.h),
          Text(
            'Last update ${incident.lastUpdateLabel}',
            style: TextStyle(fontSize: 12.sp, color: muted),
          ),
          Padding(
            padding: EdgeInsets.symmetric(vertical: 14.h),
            child: Divider(height: 1, color: dividerColor),
          ),
          if (active || resolved)
            HeroSeverityChip(severity: incident.severity)
          else
            SeverityChip(severity: incident.severity),
          SizedBox(height: 10.h),
          Text(
            incident.addressText,
            style: TextStyle(
              fontSize: 14.sp,
              fontWeight: FontWeight.w600,
              color: onDark,
            ),
          ),
          SizedBox(height: 8.h),
          Text(
            'Reported ${incident.reportedDateLabel} · ${incident.reportedAtLabel}',
            style: TextStyle(fontSize: 12.sp, color: muted),
          ),
        ],
      ),
    );
  }
}

String _heroStatusMessage(Incident incident) {
  if (incident.status == IncidentStatus.resolved) {
    return 'The fire incident has been resolved.';
  }
  for (final u in incident.updates.reversed) {
    if (u.status == incident.status) return u.message;
  }
  return incident.updates.isEmpty
      ? incident.description
      : incident.updates.last.message;
}

class _IncidentTeamCard extends StatelessWidget {
  const _IncidentTeamCard({required this.incident});

  final Incident incident;

  @override
  Widget build(BuildContext context) {
    final team = incident.team;
    if (team == null) {
      if (incident.status.stageIndex >= 2 || !incident.status.isActive) {
        return const SizedBox.shrink();
      }
      return Material(
        color: Fw69Colors.neutralSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16.r),
          side: const BorderSide(color: Fw69Colors.neutralBorder),
        ),
        child: Padding(
          padding: EdgeInsets.all(16.w),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40.w,
                height: 40.w,
                decoration: BoxDecoration(
                  color: Fw69Colors.neutralBg,
                  borderRadius: BorderRadius.circular(10.r),
                ),
                child: Icon(
                  Icons.schedule,
                  size: 22.sp,
                  color: Fw69Colors.neutralTextMuted,
                ),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Response team',
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: Fw69Colors.neutralTextMuted,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      'Awaiting dispatch',
                      style: TextStyle(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      'A team will be assigned after barangay command dispatches responders.',
                      style: TextStyle(
                        fontSize: 13.sp,
                        color: Fw69Colors.neutralTextMuted,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    final distance = team.distanceKm ?? incident.distanceKm;
    final finished = !incident.status.isActive;
    final onSceneSince = _onSceneSinceLabel(incident);

    return Material(
      color: Fw69Colors.neutralSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16.r),
        side: const BorderSide(color: Fw69Colors.neutralBorder),
      ),
      child: Padding(
        padding: EdgeInsets.all(16.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Response team',
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: Fw69Colors.neutralTextMuted,
                        ),
                      ),
                      SizedBox(height: 4.h),
                      Text(
                        team.name,
                        style: TextStyle(
                          fontSize: 18.sp,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 2.h),
                      Text(
                        team.station,
                        style: TextStyle(
                          fontSize: 13.sp,
                          color: Fw69Colors.neutralTextMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                finished
                    ? const _TeamCompletedChip()
                    : IncidentTeamStatusChip(status: incident.status),
              ],
            ),
            Padding(
              padding: EdgeInsets.symmetric(vertical: 14.h),
              child: const Divider(height: 1, color: Fw69Colors.neutralBorder),
            ),
            if (finished)
              Row(
                children: [
                  Icon(
                    Icons.location_on,
                    size: 18.sp,
                    color: Fw69Colors.teamAvailableText,
                  ),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: Text(
                      onSceneSince != null
                          ? 'Response Team On Scene since $onSceneSince'
                          : 'Response team completed this assignment.',
                      style: TextStyle(
                        fontSize: 13.sp,
                        fontWeight: FontWeight.w600,
                        color: Fw69Colors.teamAvailableText,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              )
            else
              Row(
                children: [
                  Expanded(
                    child: _DetailMetricColumn(
                      label: 'ETA',
                      value: team.etaMin != null ? '${team.etaMin}' : '—',
                      unit: team.etaMin != null ? 'min' : '',
                    ),
                  ),
                  Expanded(
                    child: _DetailMetricColumn(
                      label: 'Distance',
                      value: '$distance',
                      unit: 'km',
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _TeamCompletedChip extends StatelessWidget {
  const _TeamCompletedChip();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: Fw69Colors.teamAvailableBg,
        border: Border.all(color: Fw69Colors.teamAvailableBorder),
        borderRadius: BorderRadius.circular(6.r),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.place_outlined,
            size: 14.sp,
            color: Fw69Colors.teamAvailableText,
          ),
          SizedBox(width: 4.w),
          Text(
            'Completed',
            style: TextStyle(
              color: Fw69Colors.teamAvailableText,
              fontSize: 12.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _IncidentReinforcementCard extends StatelessWidget {
  const _IncidentReinforcementCard({required this.reinforcement});

  final ReinforcementInfo reinforcement;

  @override
  Widget build(BuildContext context) {
    final etaLabel = reinforcement.etaMin != null
        ? '${reinforcement.etaMin} min'
        : reinforcement.statusLabel.toLowerCase().contains('scene')
        ? 'Arrived'
        : 'Pending';

    return Material(
      color: Fw69Colors.alertHighBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16.r),
        side: const BorderSide(color: Fw69Colors.alertHighBorder),
      ),
      child: Padding(
        padding: EdgeInsets.all(16.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  Icons.group_outlined,
                  size: 20.sp,
                  color: Fw69Colors.alertHighText,
                ),
                SizedBox(width: 8.w),
                Expanded(
                  child: Text(
                    'Additional Response Team Requested',
                    style: TextStyle(
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w800,
                      color: Fw69Colors.alertHighText,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: 14.h),
            Row(
              children: [
                Expanded(
                  child: _ReinforcementMetric(
                    label: 'Team',
                    value: reinforcement.team,
                  ),
                ),
                Expanded(
                  child: _ReinforcementMetric(
                    label: 'Status',
                    value: reinforcement.statusLabel,
                  ),
                ),
                Expanded(
                  child: _ReinforcementMetric(label: 'ETA', value: etaLabel),
                ),
              ],
            ),
            SizedBox(height: 12.h),
            Text(
              'Dispatch: Dispatched',
              style: TextStyle(
                fontSize: 12.sp,
                color: Fw69Colors.neutralTextMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReinforcementMetric extends StatelessWidget {
  const _ReinforcementMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 11.sp, color: Fw69Colors.neutralTextMuted),
        ),
        SizedBox(height: 4.h),
        Text(
          value,
          style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w800),
        ),
      ],
    );
  }
}

String? _onSceneSinceLabel(Incident incident) {
  final arrived = incident.team?.arrivedAt;
  if (arrived != null && arrived.isNotEmpty) return arrived;
  for (final u in incident.updates) {
    if (u.status == IncidentStatus.onScene) return u.timeLabel;
  }
  return null;
}

class _DetailMetricColumn extends StatelessWidget {
  const _DetailMetricColumn({
    required this.label,
    required this.value,
    required this.unit,
  });

  final String label;
  final String value;
  final String unit;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 12.sp, color: Fw69Colors.neutralTextMuted),
        ),
        SizedBox(height: 4.h),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              value,
              style: TextStyle(fontSize: 22.sp, fontWeight: FontWeight.w800),
            ),
            if (unit.isNotEmpty) ...[
              SizedBox(width: 4.w),
              Text(
                unit,
                style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w600),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _IncidentProgressTimeline extends StatelessWidget {
  const _IncidentProgressTimeline({required this.incident});

  final Incident incident;

  @override
  Widget build(BuildContext context) {
    final currentIdx = incident.status.stageIndex;
    final finished = !incident.status.isActive;

    return Material(
      color: Fw69Colors.neutralSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16.r),
        side: const BorderSide(color: Fw69Colors.neutralBorder),
      ),
      child: Padding(
        padding: EdgeInsets.all(16.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Incident progress',
              style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w800),
            ),
            SizedBox(height: 16.h),
            for (var i = 0; i < incidentStages.length; i++) ...[
              _TimelineRow(
                stage: incidentStages[i],
                update: _updateForStage(incident, incidentStages[i]),
                isComplete: finished || i < currentIdx,
                isCurrent: incident.status.isActive && i == currentIdx,
                isLast: i == incidentStages.length - 1,
              ),
            ],
          ],
        ),
      ),
    );
  }

  IncidentUpdate? _updateForStage(Incident incident, IncidentStatus stage) {
    for (final u in incident.updates) {
      if (u.status == stage) return u;
    }
    return null;
  }
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({
    required this.stage,
    required this.update,
    required this.isComplete,
    required this.isCurrent,
    required this.isLast,
  });

  final IncidentStatus stage;
  final IncidentUpdate? update;
  final bool isComplete;
  final bool isCurrent;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final pending = !isComplete && !isCurrent;
    final title = _timelineTitle(stage);

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              _TimelineNode(
                complete: isComplete,
                current: isCurrent,
                stage: stage,
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 2.w,
                    margin: EdgeInsets.symmetric(vertical: 4.h),
                    color: isComplete
                        ? Fw69Colors.neutralActive
                        : Fw69Colors.neutralBorder,
                  ),
                ),
            ],
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 16.h),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Text(
                              title,
                              style: TextStyle(
                                fontSize: 14.sp,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (isCurrent) ...[
                              SizedBox(width: 8.w),
                              Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 6.w,
                                  vertical: 2.h,
                                ),
                                decoration: BoxDecoration(
                                  color: Fw69Colors.alertCriticalBg,
                                  borderRadius: BorderRadius.circular(4.r),
                                ),
                                child: Text(
                                  'Current',
                                  style: TextStyle(
                                    fontSize: 10.sp,
                                    fontWeight: FontWeight.w700,
                                    color: Fw69Colors.alertCriticalText,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      Text(
                        pending ? 'Pending' : (update?.timeLabel ?? ''),
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: Fw69Colors.neutralTextMuted,
                        ),
                      ),
                    ],
                  ),
                  if (update != null && !pending) ...[
                    SizedBox(height: 4.h),
                    Text(
                      update!.message,
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: Fw69Colors.neutralTextMuted,
                        height: 1.35,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TimelineNode extends StatelessWidget {
  const _TimelineNode({
    required this.complete,
    required this.current,
    required this.stage,
  });

  final bool complete;
  final bool current;
  final IncidentStatus stage;

  @override
  Widget build(BuildContext context) {
    if (current) {
      return Container(
        width: 28.w,
        height: 28.h,
        decoration: const BoxDecoration(
          color: Fw69Colors.primary,
          shape: BoxShape.circle,
        ),
        child: Icon(
          homeAlertStatusIcon(stage),
          size: 16.sp,
          color: Fw69Colors.neutralOnDark,
        ),
      );
    }
    if (complete) {
      return Container(
        width: 28.w,
        height: 28.h,
        decoration: const BoxDecoration(
          color: Fw69Colors.neutralActive,
          shape: BoxShape.circle,
        ),
        child: Icon(Icons.check, size: 16.sp, color: Fw69Colors.neutralOnDark),
      );
    }
    return Container(
      width: 28.w,
      height: 28.h,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Fw69Colors.neutralBorder, width: 2),
      ),
      child: Icon(
        _detailTimelinePendingIcon(stage),
        size: 14.sp,
        color: Fw69Colors.neutralTextMuted,
      ),
    );
  }
}

class _IncidentLiveVideoBlock extends StatelessWidget {
  const _IncidentLiveVideoBlock({required this.incident});

  final Incident incident;

  @override
  Widget build(BuildContext context) {
    if (!incident.hasVideo) {
      return Container(
        padding: EdgeInsets.symmetric(vertical: 28.h, horizontal: 16.w),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12.r),
          border: Border.all(
            color: Fw69Colors.neutralBorder,
            style: BorderStyle.solid,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.videocam_off_outlined,
              size: 20.sp,
              color: Fw69Colors.neutralTextMuted,
            ),
            SizedBox(width: 8.w),
            Flexible(
              child: Text(
                'No live video available for this incident.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.sp,
                  color: Fw69Colors.neutralTextMuted,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final since = incident.reportedAtLabel;

    return Material(
      color: Fw69Colors.neutralSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16.r),
        side: const BorderSide(color: Fw69Colors.neutralBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 16 / 10,
            child: Stack(
              fit: StackFit.expand,
              children: [
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFF374151), Color(0xFF1F2937)],
                    ),
                  ),
                ),
                Center(
                  child: Icon(
                    Icons.videocam,
                    size: 48.sp,
                    color: Colors.white24,
                  ),
                ),
                Positioned(
                  left: 12.w,
                  top: 12.h,
                  child: Row(
                    children: [
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 8.w,
                          vertical: 4.h,
                        ),
                        decoration: BoxDecoration(
                          color: Fw69Colors.primary,
                          borderRadius: BorderRadius.circular(4.r),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6.w,
                              height: 6.w,
                              decoration: const BoxDecoration(
                                color: Fw69Colors.neutralOnDark,
                                shape: BoxShape.circle,
                              ),
                            ),
                            SizedBox(width: 4.w),
                            Text(
                              'LIVE',
                              style: TextStyle(
                                color: Fw69Colors.neutralOnDark,
                                fontSize: 11.sp,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(width: 8.w),
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 8.w,
                          vertical: 4.h,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(4.r),
                        ),
                        child: Text(
                          'Since $since',
                          style: TextStyle(
                            color: Fw69Colors.neutralOnDark,
                            fontSize: 11.sp,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.all(14.w),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Your live video',
                        style: TextStyle(
                          fontSize: 15.sp,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 2.h),
                      Text(
                        'Your live video',
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: Fw69Colors.neutralTextMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.verified_user_outlined,
                      size: 16.sp,
                      color: Fw69Colors.teamAvailableText,
                    ),
                    SizedBox(width: 4.w),
                    Text(
                      'Sent to responders',
                      style: TextStyle(
                        fontSize: 12.sp,
                        fontWeight: FontWeight.w600,
                        color: Fw69Colors.teamAvailableText,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _IncidentInfoCard extends StatelessWidget {
  const _IncidentInfoCard({required this.incident});

  final Incident incident;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Fw69Colors.neutralSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16.r),
        side: const BorderSide(color: Fw69Colors.neutralBorder),
      ),
      child: Padding(
        padding: EdgeInsets.all(16.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Fire incident information',
              style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w800),
            ),
            SizedBox(height: 12.h),
            _InfoRow(
              label: 'Incident location',
              value: '${incident.addressText}, ${incident.area}',
            ),
            const Divider(height: 24, color: Fw69Colors.neutralBorder),
            _InfoRow(label: 'Report description', value: incident.description),
            const Divider(height: 24, color: Fw69Colors.neutralBorder),
            _InfoRow(
              label: 'Time reported',
              value:
                  '${incident.reportedDateLabel} · ${incident.reportedAtLabel}',
            ),
            const Divider(height: 24, color: Fw69Colors.neutralBorder),
            _InfoRow(label: 'Last update', value: incident.lastUpdateLabel),
            const Divider(height: 24, color: Fw69Colors.neutralBorder),
            _InfoRow(
              label: 'Current status',
              valueWidget: incident.status.isActive
                  ? HomeAlertStatusChip(status: incident.status)
                  : MyReportStatusChip(status: incident.status),
            ),
            const Divider(height: 24, color: Fw69Colors.neutralBorder),
            _InfoRow(
              label: 'Severity',
              valueWidget: SeverityChip(severity: incident.severity),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, this.value, this.valueWidget})
    : assert(value != null || valueWidget != null);

  final String label;
  final String? value;
  final Widget? valueWidget;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 12.sp, color: Fw69Colors.neutralTextMuted),
        ),
        SizedBox(height: 6.h),
        valueWidget ??
            Text(
              value!,
              style: TextStyle(
                fontSize: 14.sp,
                fontWeight: FontWeight.w600,
                height: 1.35,
              ),
            ),
      ],
    );
  }
}

IconData _detailStatusIcon(IncidentStatus status) {
  return switch (status) {
    IncidentStatus.responding => Icons.local_shipping_outlined,
    IncidentStatus.onScene => Icons.place_outlined,
    IncidentStatus.dispatched => Icons.local_shipping_outlined,
    IncidentStatus.verified => Icons.verified_outlined,
    IncidentStatus.submitted ||
    IncidentStatus.underReview => Icons.report_outlined,
    _ => Icons.local_fire_department_outlined,
  };
}

IconData _detailTimelinePendingIcon(IncidentStatus status) {
  return switch (status) {
    IncidentStatus.onScene => Icons.visibility_outlined,
    IncidentStatus.contained => Icons.local_fire_department_outlined,
    IncidentStatus.resolved => Icons.check_circle_outline,
    _ => Icons.radio_button_unchecked,
  };
}

String _timelineTitle(IncidentStatus status) {
  return switch (status) {
    IncidentStatus.submitted => 'Reported',
    IncidentStatus.verified => 'Verified',
    IncidentStatus.dispatched => 'Dispatched',
    IncidentStatus.responding => 'En Route',
    IncidentStatus.onScene => 'On Scene',
    IncidentStatus.contained => 'Contained',
    IncidentStatus.resolved => 'Resolved',
    IncidentStatus.underReview => 'Under Review',
    IncidentStatus.closed => 'Closed',
  };
}

class TrackingScreen extends StatefulWidget {
  const TrackingScreen({super.key, required this.id});

  final String id;

  @override
  State<TrackingScreen> createState() => _TrackingScreenState();
}

class _TrackingScreenState extends State<TrackingScreen>
    with WidgetsBindingObserver {
  ResidentAppState? _app;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = ResidentScope.of(context);
    if (_app == next) return;
    _app?.removeListener(_handleAppChanged);
    _app = next;
    _app?.addListener(_handleAppChanged);
    _startPolling();
  }

  void _handleAppChanged() {
    final app = _app;
    if (app == null || !app.canTrackOwnedIncident(widget.id)) {
      _poll?.cancel();
      _poll = null;
      if (app?.trackingIncidentId == widget.id) {
        app?.stopOwnedIncidentTracking(widget.id);
      }
    }
  }

  void _startPolling() {
    _poll?.cancel();
    final app = _app;
    if (app == null || app.useMock || !app.canTrackOwnedIncident(widget.id)) {
      return;
    }
    // didChangeDependencies can run during build; do not notify the app's
    // ancestor state synchronously until the tracking screen is mounted.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && identical(_app, app) && _poll?.isActive == true &&
          app.canTrackOwnedIncident(widget.id)) {
        unawaited(app.openOwnedIncidentTracking(widget.id));
      }
    });
    _poll = Timer.periodic(const Duration(seconds: 5), (timer) {
      if (app.trackingIncidentId == widget.id) {
        if (!app.trackingConnected || timer.tick % 6 == 0) {
          unawaited(app.refreshOwnedIncidentTracking(widget.id));
        } else if (mounted) {
          setState(() {});
        }
      } else if (app.canTrackOwnedIncident(widget.id)) {
        unawaited(app.openOwnedIncidentTracking(widget.id));
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startPolling();
    } else {
      _poll?.cancel();
      _poll = null;
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    _app?.removeListener(_handleAppChanged);
    WidgetsBinding.instance.removeObserver(this);
    _app?.stopOwnedIncidentTracking(widget.id, notify: false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = _app ?? ResidentScope.of(context);
    final incident = app.getIncident(widget.id);
    final allowed = app.canTrackOwnedIncident(widget.id);
    final team = incident?.team;
    final titleTeam = team?.name;
    final headerTitle = titleTeam != null
        ? 'Team tracking · $titleTeam'
        : 'Team tracking';
    final headerSubtitle = incident != null
        ? '#${incident.incidentCode}'
        : null;
    final responderPoints = <String, IncidentPoint>{};
    final responderRoutes = <String, List<IncidentPoint>>{};
    final timing = <String, Map<String, dynamic>>{};
    if (allowed) {
      for (final row in app.trackingResponderLocations) {
        final point = incidentPointFromLocation({'type': 'Point', 'coordinates': row['coordinates']});
        final key = row['trackingId']?.toString() ?? 'legacy/${responderPoints.length}';
        if (point != null) responderPoints[key] = point;
        if (const bool.fromEnvironment('FIREWATCH_TRACKING_STATS')) timing[key] = row;
        final route = row['route'];
        if (route is Map && route['coordinates'] is List) {
          final line = <IncidentPoint>[
            for (final coordinates in route['coordinates'] as List)
              if (incidentPointFromLocation({'type': 'Point', 'coordinates': coordinates}) case final point?) point,
          ];
          if (line.length >= 2 && line.length == (route['coordinates'] as List).length) {
            responderRoutes[key] = remainingResponseLine(line, route['progress']);
          }
        }
      }
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        if (incident?.mapPoint != null)
          Positioned.fill(
            child: ManilaMap(
              interactive: true,
              fitTrackingPoints: true,
              focus: incident!.mapPoint,
              responderPoints: responderPoints,
              responderRoutes: responderRoutes,
              onResponderRendered: timing.isEmpty ? null : (key) {
                final row = timing[key];
                final capture = DateTime.tryParse(row?['capturedAt']?.toString() ?? '');
                final upload = DateTime.tryParse(row?['uploadStartedAt']?.toString() ?? '');
                final receipt = DateTime.tryParse(row?['receivedAt']?.toString() ?? '');
                if (capture == null || upload == null || receipt == null) return;
                final render = DateTime.now();
                debugPrint('Tracking timing (ms) captureToUpload=${upload.difference(capture).inMilliseconds} '
                    'uploadToServer=${receipt.difference(upload).inMilliseconds} '
                    'serverToRender=${render.difference(receipt).inMilliseconds} '
                    'captureToRender=${render.difference(capture).inMilliseconds}');
              },
              incidentMarkers: [
                (
                  point: incident.mapPoint!,
                  severity: incident.severity.name,
                  active: incident.status.isActive,
                  responder: false,
                ),
              ],
            ),
          )
        else
          const Positioned.fill(child: ColoredBox(color: Fw69Colors.neutralBg)),
        if (allowed)
          Positioned(
            left: 16.w,
            right: 16.w,
            top: 84.h,
            child: _ResidentResponderStatus(
              locations: app.trackingResponderLocations,
              error: app.trackingError,
              connected: app.trackingConnected,
            ),
          ),
        Column(
          children: [
            _TrackingFloatingHeader(
              title: headerTitle,
              subtitle: headerSubtitle,
              onBack: app.back,
            ),
            const Spacer(),
          ],
        ),
        Positioned(
          left: 16.w,
          right: 16.w,
          bottom: 16.h,
          child: _TrackingBottomCard(
            incident: incident,
            team: team,
            allowed: allowed,
            onViewProgress: app.back,
            onGoBack: app.back,
          ),
        ),
      ],
    );
  }
}

class _ResidentResponderStatus extends StatelessWidget {
  const _ResidentResponderStatus({
    required this.locations,
    required this.error,
    required this.connected,
  });
  final List<Map<String, dynamic>> locations;
  final String? error;
  final bool connected;

  String _summary(Map<String, dynamic> row) {
    final captured = DateTime.tryParse((row['freshnessAt'] ?? row['capturedAt'])?.toString() ?? '');
    final seconds = captured == null ? null : DateTime.now().difference(captured).inSeconds.clamp(0, 999999);
    final accuracy = row['accuracyMeters'];
    final state = !connected || seconds == null || seconds >= 30 ? 'Last known'
        : accuracy is num && accuracy > 35 ? 'Approximate' : 'Live';
    final route = row['route'];
    final progress = route is Map ? route['progress'] : null;
    final eta = progress is Map ? progress['remainingDurationSeconds']
        : route is Map ? route['durationSeconds'] : null;
    final distance = progress is Map ? progress['remainingDistanceMeters']
        : route is Map ? route['distanceMeters'] : null;
    return [
      row['teamName'] ?? 'Response team',
      state,
      if (seconds != null) '${seconds}s ago',
      if (accuracy is num) '±${accuracy.round()} m',
      if (eta is num && distance is num) '${(eta / 60).ceil()} min · ${(distance / 1000).toStringAsFixed(1)} km',
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Fw69Colors.neutralSurface,
      elevation: 3,
      borderRadius: BorderRadius.circular(14.r),
      child: Padding(
        padding: EdgeInsets.all(12.w),
        child: error != null
            ? Text(
                error!,
                style: TextStyle(
                  fontSize: 12.sp,
                  color: Fw69Colors.neutralTextMuted,
                ),
              )
            : locations.isEmpty
            ? Text(
                'Waiting for assigned responders to share a location…',
                style: TextStyle(
                  fontSize: 12.sp,
                  color: Fw69Colors.neutralTextMuted,
                ),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Assigned response teams',
                    style: TextStyle(
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w700,
                      color: Fw69Colors.neutralText,
                    ),
                  ),
                  SizedBox(height: 6.h),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: 100.h),
                    child: SingleChildScrollView(child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                  for (final row in locations)
                    Padding(
                      padding: EdgeInsets.only(top: 3.h),
                      child: Text(
                        _summary(row),
                        style: TextStyle(
                          fontSize: 11.sp,
                          color: Fw69Colors.neutralTextMuted,
                        ),
                      ),
                    ),
                      ],
                    )),
                  ),
                ],
              ),
      ),
    );
  }
}

class _TrackingFloatingHeader extends StatelessWidget {
  const _TrackingFloatingHeader({
    required this.title,
    required this.subtitle,
    required this.onBack,
  });

  final String title;
  final String? subtitle;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(12.w, 8.h, 16.w, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Material(
            color: Fw69Colors.neutralSurface,
            elevation: 2,
            shadowColor: Colors.black.withValues(alpha: 0.08),
            shape: const CircleBorder(),
            child: InkWell(
              onTap: onBack,
              customBorder: const CircleBorder(),
              child: SizedBox(
                width: 44.w,
                height: 44.w,
                child: Icon(
                  Icons.arrow_back,
                  size: 22.sp,
                  color: Fw69Colors.neutralText,
                ),
              ),
            ),
          ),
          SizedBox(width: 10.w),
          Expanded(
            child: Material(
              color: Fw69Colors.neutralSurface,
              elevation: 2,
              shadowColor: Colors.black.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(16.r),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 15.sp,
                        fontWeight: FontWeight.w800,
                        height: 1.2,
                      ),
                    ),
                    if (subtitle != null) ...[
                      SizedBox(height: 2.h),
                      Text(
                        subtitle!,
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: Fw69Colors.neutralTextMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TrackingBottomCard extends StatelessWidget {
  const _TrackingBottomCard({
    required this.incident,
    required this.team,
    required this.allowed,
    required this.onViewProgress,
    required this.onGoBack,
  });

  final Incident? incident;
  final ResponseTeamInfo? team;
  final bool allowed;
  final VoidCallback onViewProgress;
  final VoidCallback onGoBack;

  @override
  Widget build(BuildContext context) {
    final content = _resolveTrackingCardContent(
      incident: incident,
      team: team,
      allowed: allowed,
    );

    return Material(
      color: Fw69Colors.neutralSurface,
      elevation: 6,
      shadowColor: Colors.black.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(20.r),
      child: Padding(
        padding: EdgeInsets.all(18.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44.w,
                  height: 44.w,
                  decoration: BoxDecoration(
                    color: content.iconBg,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(content.icon, size: 22.sp, color: content.iconFg),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        content.title,
                        style: TextStyle(
                          fontSize: 16.sp,
                          fontWeight: FontWeight.w800,
                          height: 1.25,
                        ),
                      ),
                      if (content.subtitle != null) ...[
                        SizedBox(height: 4.h),
                        Text(
                          content.subtitle!,
                          style: TextStyle(
                            fontSize: 13.sp,
                            color: Fw69Colors.neutralTextMuted,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(height: 14.h),
            Text(
              content.body,
              style: TextStyle(
                fontSize: 14.sp,
                color: Fw69Colors.neutralTextMuted,
                height: 1.45,
              ),
            ),
            SizedBox(height: 16.h),
            if (content.showProgressCta)
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: Fw69Colors.neutralActive,
                  minimumSize: Size.fromHeight(48.h),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                ),
                onPressed: onViewProgress,
                child: Text(
                  'View incident progress',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15.sp,
                  ),
                ),
              )
            else
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: Size.fromHeight(48.h),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  side: const BorderSide(color: Fw69Colors.neutralBorder),
                ),
                onPressed: onGoBack,
                child: Text(
                  'Go back',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 15.sp,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TrackingCardContent {
  const _TrackingCardContent({
    required this.icon,
    required this.iconBg,
    required this.iconFg,
    required this.title,
    required this.body,
    this.subtitle,
    this.showProgressCta = false,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconFg;
  final String title;
  final String? subtitle;
  final String body;
  final bool showProgressCta;
}

_TrackingCardContent _resolveTrackingCardContent({
  required Incident? incident,
  required ResponseTeamInfo? team,
  required bool allowed,
}) {
  if (incident == null) {
    return const _TrackingCardContent(
      icon: Icons.info_outline,
      iconBg: Fw69Colors.neutralBg,
      iconFg: Fw69Colors.neutralTextMuted,
      title: 'Incident not found',
      body: 'This tracking link is no longer valid. Go back and open the incident from alerts or your reports.',
      showProgressCta: false,
    );
  }
  if (!allowed) {
    return const _TrackingCardContent(
      icon: Icons.lock_outline,
      iconBg: Fw69Colors.neutralBg,
      iconFg: Fw69Colors.neutralTextMuted,
      title: 'Tracking not available',
      body: 'Team tracking is available for fires you report. Verified residents can follow teams on nearby alerts.',
      showProgressCta: false,
    );
  }
  if (team == null) {
    return const _TrackingCardContent(
      icon: Icons.schedule,
      iconBg: Fw69Colors.teamDispatchedBg,
      iconFg: Fw69Colors.teamDispatchedText,
      title: 'Awaiting dispatch',
      body: 'Live tracking starts when a response team is assigned and dispatched. You can still follow updates on the incident.',
      showProgressCta: false,
    );
  }

  final status = incident.status;
  final arrivedAt =
      team.arrivedAt ??
      _trackingUpdateFor(incident, IncidentStatus.onScene)?.timeLabel;
  final distance = team.distanceKm ?? incident.distanceKm;

  return switch (status) {
    IncidentStatus.dispatched => _TrackingCardContent(
      icon: Icons.local_shipping_outlined,
      iconBg: Fw69Colors.teamDispatchedBg,
      iconFg: Fw69Colors.teamDispatchedText,
      title: 'Response team dispatched',
      subtitle: '${team.name} · ${team.station}',
      body: 'Responders are preparing to leave the station. Live map tracking will appear here when they are en route.',
      showProgressCta: true,
    ),
    IncidentStatus.responding => _TrackingCardContent(
      icon: Icons.fire_truck_outlined,
      iconBg: Fw69Colors.teamEnRouteBg,
      iconFg: Fw69Colors.teamEnRouteText,
      title: 'Response team en route',
      subtitle: team.etaMin != null
          ? '${team.name} · ETA ${team.etaMin} min · $distance km away'
          : '${team.name} · $distance km away',
      body: 'The team is traveling to the incident. We will update you when they arrive on scene.',
      showProgressCta: true,
    ),
    IncidentStatus.onScene => _TrackingCardContent(
      icon: Icons.location_on,
      iconBg: Fw69Colors.teamAvailableBg,
      iconFg: Fw69Colors.teamAvailableText,
      title: 'Response Team On Scene',
      subtitle: arrivedAt != null
          ? '${team.name} arrived at $arrivedAt'
          : '${team.name} is on scene',
      body: "Firefighting is underway. We'll notify you when the fire is contained.",
      showProgressCta: true,
    ),
    IncidentStatus.contained => _TrackingCardContent(
      icon: Icons.check_circle_outline,
      iconBg: Fw69Colors.teamAvailableBg,
      iconFg: Fw69Colors.teamAvailableText,
      title: 'Fire contained',
      subtitle: team.name,
      body: 'The main fire is contained. Responders may remain on scene for overhaul and safety checks.',
      showProgressCta: true,
    ),
    _ => _TrackingCardContent(
      icon: Icons.info_outline,
      iconBg: Fw69Colors.neutralBg,
      iconFg: Fw69Colors.neutralTextMuted,
      title: homeStatusLabel(status),
      subtitle: team.name,
      body: 'Open incident progress for the full timeline and status history.',
      showProgressCta: true,
    ),
  };
}

IncidentUpdate? _trackingUpdateFor(Incident incident, IncidentStatus status) {
  for (final u in incident.updates) {
    if (u.status == status) return u;
  }
  return null;
}
