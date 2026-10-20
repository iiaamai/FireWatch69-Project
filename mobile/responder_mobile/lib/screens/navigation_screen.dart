import 'package:flutter/material.dart';

import '../app.dart';
import '../constants.dart';
import '../state/responder_app_state.dart';
import '../data/seed_data.dart';
import '../fw_screen.dart';
import '../models/models.dart';
import '../widgets/fw_widgets.dart';

class NavigationScreen extends StatelessWidget {
  const NavigationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = ResponderScope.of(context);
    final incident = state.detailIncident;
    if (incident == null) return const SizedBox.shrink();

    return Material(
      color: Fw69Colors.neutralBg,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const Positioned.fill(child: MapPlaceholder()),
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                _ManeuverBanner(onClose: state.endNavigation),
                Padding(
                  padding: EdgeInsets.fromLTRB(12.w, 10.h, 12.w, 0),
                  child: Row(
                    children: [
                      _Chip(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 8.w,
                              height: 8.h,
                              decoration: const BoxDecoration(color: Color(0xFF22C55E), shape: BoxShape.circle),
                            ),
                            SizedBox(width: 6.w),
                            Text('Live Location: ON', style: TextStyle(fontSize: 11.sp, fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                      SizedBox(width: 8.w),
                      _Chip(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.local_fire_department, size: 14.sp, color: Fw69Colors.primary),
                            SizedBox(width: 4.w),
                            Text(incident.incidentCode, style: TextStyle(fontSize: 11.sp, fontWeight: FontWeight.w700)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            right: 12.w,
            bottom: 280.h,
            child: Column(
              children: [
                _MapControlButton(icon: Icons.add, onTap: () {}),
                SizedBox(height: 8.h),
                _MapControlButton(icon: Icons.remove, onTap: () {}),
                SizedBox(height: 8.h),
                _MapControlButton(icon: Icons.navigation, onTap: () {}),
              ],
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: _NavigationSheet(
              incident: incident,
              onMarkOnScene: () => _confirmMarkOnScene(context, state, incident.id),
            ),
          ),
        ],
      ),
    );
  }

  static Future<void> _confirmMarkOnScene(BuildContext context, ResponderAppState state, String id) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Mark on scene?'),
        content: const Text('This mock does not check GPS. Command would be notified in production.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Confirm')),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      state.setIncidentStatus(id, IncidentStatus.onScene, 'Manual on scene');
      state.endNavigation();
    }
  }
}

class _ManeuverBanner extends StatelessWidget {
  const _ManeuverBanner({required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(12.w, 8.h, 12.w, 0),
      child: Material(
        color: Fw69Colors.neutralText,
        borderRadius: BorderRadius.circular(16.r),
        child: Padding(
          padding: EdgeInsets.fromLTRB(12.w, 12.h, 8.w, 12.h),
          child: Row(
            children: [
              Container(
                width: 44.w,
                height: 44.h,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.turn_right, color: Colors.white, size: 24.sp),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      navigationTurnInstruction,
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16.sp, height: 1.2),
                    ),
                    Text(
                      navigationTurnDistance,
                      style: TextStyle(color: Fw69Colors.teamDispatchedBorder, fontSize: 13.sp, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onClose,
                icon: Icon(Icons.close, color: Colors.white, size: 22.sp),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Fw69Colors.neutralSurface,
      elevation: 2,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(20.r),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
        child: child,
      ),
    );
  }
}

class _MapControlButton extends StatelessWidget {
  const _MapControlButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Fw69Colors.neutralSurface,
      elevation: 2,
      borderRadius: BorderRadius.circular(10.r),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10.r),
        child: SizedBox(
          width: 40.w,
          height: 40.h,
          child: Icon(icon, size: 20.sp, color: Fw69Colors.neutralText),
        ),
      ),
    );
  }
}

class _NavigationSheet extends StatelessWidget {
  const _NavigationSheet({required this.incident, required this.onMarkOnScene});

  final AssignedIncident incident;
  final VoidCallback onMarkOnScene;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Fw69Colors.neutralSurface,
      elevation: 12,
      borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 16.h),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${incident.etaMin} min',
                    style: TextStyle(fontSize: 32.sp, fontWeight: FontWeight.w800, height: 1),
                  ),
                  SizedBox(width: 10.w),
                  Padding(
                    padding: EdgeInsets.only(bottom: 4.h),
                    child: Text(
                      '${incident.distanceKm} km',
                      style: TextStyle(fontSize: 16.sp, color: Fw69Colors.neutralTextMuted, fontWeight: FontWeight.w600),
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
                    decoration: BoxDecoration(
                      color: Fw69Colors.teamAvailableBg,
                      borderRadius: BorderRadius.circular(20.r),
                      border: Border.all(color: Fw69Colors.teamAvailableBorder),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.route, size: 14.sp, color: Fw69Colors.teamAvailableText),
                        SizedBox(width: 4.w),
                        Text('On route', style: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.w600, color: Fw69Colors.teamAvailableText)),
                      ],
                    ),
                  ),
                ],
              ),
              SizedBox(height: 6.h),
              Text(
                navigationArriveLabel,
                style: TextStyle(fontSize: 11.sp, color: Fw69Colors.neutralTextMuted, letterSpacing: 0.2),
              ),
              SizedBox(height: 12.h),
              Container(
                padding: EdgeInsets.all(12.w),
                decoration: BoxDecoration(
                  color: Fw69Colors.neutralBg,
                  borderRadius: BorderRadius.circular(12.r),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.traffic, size: 20.sp, color: Fw69Colors.alertHighText),
                    SizedBox(width: 10.w),
                    Expanded(
                      child: Text(
                        navigationTrafficNote,
                        style: TextStyle(fontSize: 12.sp, height: 1.35, color: Fw69Colors.neutralText),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 14.h),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          shortAddress(incident.addressText),
                          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.sp),
                        ),
                        SizedBox(height: 4.h),
                        Text(
                          '${incident.teamName} · ${incident.alarm}',
                          style: TextStyle(fontSize: 12.sp, color: Fw69Colors.neutralTextMuted),
                        ),
                      ],
                    ),
                  ),
                  SeverityChip(severity: incident.severity),
                ],
              ),
              SizedBox(height: 16.h),
              OutlinedButton.icon(
                onPressed: onMarkOnScene,
                style: OutlinedButton.styleFrom(
                  minimumSize: Size(double.infinity, 48.h),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24.r)),
                  side: const BorderSide(color: Fw69Colors.neutralBorder),
                ),
                icon: Icon(Icons.location_on_outlined, size: 18.sp),
                label: Text('Mark On Scene', style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w600)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
