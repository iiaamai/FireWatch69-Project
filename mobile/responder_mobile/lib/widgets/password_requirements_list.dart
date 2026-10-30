import 'package:flutter/material.dart';

import '../constants.dart';
import '../fw_screen.dart';
import '../password_policy.dart';

class PasswordRequirementsList extends StatelessWidget {
  const PasswordRequirementsList({
    super.key,
    required this.password,
    this.confirmPassword,
  });

  final String password;
  final String? confirmPassword;

  @override
  Widget build(BuildContext context) {
    final rows = <({String id, String label, bool met})>[...evaluatePasswordRequirements(password)];
    if (confirmPassword != null) {
      rows.add((
        id: 'match',
        label: 'Passwords match',
        met: confirmPassword!.isNotEmpty && confirmPassword == password,
      ));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: rows
          .map(
            (row) => Padding(
              padding: EdgeInsets.only(bottom: 6.h),
              child: Row(
                children: [
                  Icon(
                    row.met ? Icons.check_circle_outline : Icons.circle_outlined,
                    size: 16.sp,
                    color: row.met ? Fw69Colors.teamAvailableText : Fw69Colors.neutralTextMuted,
                  ),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: Text(
                      row.label,
                      style: TextStyle(
                        fontSize: 12.sp,
                        fontWeight: row.met ? FontWeight.w600 : FontWeight.w500,
                        color: row.met ? Fw69Colors.teamAvailableText : Fw69Colors.neutralTextMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          )
          .toList(),
    );
  }
}
