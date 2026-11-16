import 'package:flutter/material.dart';

/// Official crest from docs/assets/Logo (FirewatchLogo 1).
class FirewatchLogoMark extends StatelessWidget {
  const FirewatchLogoMark({
    super.key,
    this.size = 44,
    this.fit = BoxFit.cover,
    this.borderRadius,
  });

  final double size;
  final BoxFit fit;
  final BorderRadius? borderRadius;

  static const assetPath = 'assets/images/firewatch_logo.png';

  @override
  Widget build(BuildContext context) {
    final image = Image.asset(
      assetPath,
      width: size,
      height: size,
      fit: fit,
      filterQuality: FilterQuality.medium,
    );
    if (borderRadius == null) return image;
    return ClipRRect(borderRadius: borderRadius!, child: image);
  }
}