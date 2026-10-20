import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

export 'package:flutter_screenutil/flutter_screenutil.dart';

/// Magic Pattern reference frame — keep in sync with [responder_mobile/lib/fw_screen.dart].
abstract final class Fw69Design {
  static const size = Size(390, 844);
}

/// Scroll padding above the custom bottom tab bar (design px → scaled).
double get fw69NavClearance => 88.h;

/// Stacked AppBar title (eyebrow + tab name) on main tabs.
double get fw69AppBarHeight => 72.h;

SizedBox gapW(double designPx) => SizedBox(width: designPx.w);

SizedBox gapH(double designPx) => SizedBox(height: designPx.h);

EdgeInsets insetAll(double designPx) => EdgeInsets.all(designPx.w);

EdgeInsets insetSymmetric({double horizontal = 0, double vertical = 0}) =>
    EdgeInsets.symmetric(horizontal: horizontal.w, vertical: vertical.h);

EdgeInsets insetPage({double top = 12, double bottomClearance = double.nan}) =>
    EdgeInsets.fromLTRB(16.w, top.h, 16.w, bottomClearance.isNaN ? fw69NavClearance : bottomClearance.h);
