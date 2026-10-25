import 'package:flutter/material.dart';

import '../fw_screen.dart';


import '../constants.dart';
import '../models/models.dart';

class ResponderBottomNav extends StatelessWidget {
  const ResponderBottomNav({
    super.key,
    required this.tab,
    required this.unreadCount,
    required this.onSelect,
  });

  final AppTab tab;
  final int unreadCount;
  final ValueChanged<AppTab> onSelect;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Fw69Colors.neutralSurface,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: Fw69Colors.neutralBorder)),
        ),
        child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: Row(
            children: [
              _item(AppTab.incidents, Icons.local_fire_department_outlined, 'Incidents'),
              _item(AppTab.map, Icons.map_outlined, 'Map'),
              _item(AppTab.alerts, Icons.notifications_outlined, 'Alerts', badge: unreadCount),
              _item(AppTab.team, Icons.groups_outlined, 'Team'),
              _item(AppTab.profile, Icons.person_outline, 'Profile'),
            ],
          ),
        ),
        ),
      ),
    );
  }

  Widget _item(AppTab id, IconData icon, String label, {int badge = 0}) {
    final selected = tab == id;
    return Expanded(
      child: InkWell(
        onTap: () => onSelect(id),
        child: Stack(
          alignment: Alignment.topCenter,
          children: [
            if (selected)
              Positioned(
                top: 0,
                child: Container(
                  width: 32,
                  height: 3,
                  decoration: BoxDecoration(
                    color: Fw69Colors.primary,
                    borderRadius: BorderRadius.vertical(bottom: Radius.circular(4.r)),
                  ),
                ),
              ),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Icon(
                      icon,
                      color: selected ? Fw69Colors.neutralText : Fw69Colors.neutralIconInactive,
                      size: 24,
                    ),
                    if (badge > 0)
                      Positioned(
                        right: -10,
                        top: -6,
                        child: Container(
                          constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          decoration: BoxDecoration(
                            color: Fw69Colors.primary,
                            borderRadius: BorderRadius.circular(9.r),
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                          child: Text(
                            '$badge',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.white, fontSize: 10.sp, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                  ],
                ),
                SizedBox(height: 4.h),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11.sp,
                    fontWeight: FontWeight.w600,
                    color: selected ? Fw69Colors.neutralText : Fw69Colors.neutralIconInactive,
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
