import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Plain white screen background used everywhere.
class AppBackground extends StatelessWidget {
  final Widget child;

  const AppBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.white,
      child: SizedBox.expand(child: child),
    );
  }
}
