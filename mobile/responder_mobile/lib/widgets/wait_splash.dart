import 'package:flutter/material.dart';

import '../constants.dart';
import '../fw_screen.dart';

Future<T> runWithWaitSplash<T>({
  required BuildContext context,
  required String status,
  required Future<T> Function() action,
}) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierColor: Fw69Colors.neutralOnDark,
    useRootNavigator: true,
    builder: (ctx) => PopScope(
      canPop: false,
      child: WaitSplash(status: status),
    ),
  );
  try {
    return await action();
  } finally {
    navigator.pop();
  }
}

class WaitSplash extends StatelessWidget {
  const WaitSplash({super.key, required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: false),
      child: Material(
      color: Fw69Colors.neutralOnDark,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const _JiggleMark(),
            SizedBox(height: 16.h),
            Text(
              'FireWatch 69',
              style: TextStyle(
                fontSize: 20.sp,
                fontWeight: FontWeight.w800,
                color: Fw69Colors.neutralText,
              ),
            ),
            SizedBox(height: 8.h),
            Text(
              status,
              style: TextStyle(fontSize: 14.sp, color: Fw69Colors.neutralTextMuted),
            ),
            SizedBox(height: 16.h),
            const CircularProgressIndicator(color: Fw69Colors.primary),
          ],
        ),
      ),
    ),
    );
  }
}

class _JiggleMark extends StatefulWidget {
  const _JiggleMark();

  @override
  State<_JiggleMark> createState() => _JiggleMarkState();
}

class _JiggleMarkState extends State<_JiggleMark> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  )..repeat();

  late final Animation<double> _turns = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 0, end: 12 / 360), weight: 1),
    TweenSequenceItem(tween: Tween(begin: 12 / 360, end: -12 / 360), weight: 2),
    TweenSequenceItem(tween: Tween(begin: -12 / 360, end: 0), weight: 1),
  ]).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RotationTransition(
      turns: _turns,
      child: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          color: Fw69Colors.neutralActive,
          borderRadius: BorderRadius.circular(12.r),
        ),
        child: const Icon(Icons.local_fire_department, color: Fw69Colors.primary, size: 28),
      ),
    );
  }
}
