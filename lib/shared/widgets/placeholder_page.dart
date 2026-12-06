import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Temporary screen used until each real feature page is built.
class PlaceholderPage extends StatelessWidget {
  final String title;

  const PlaceholderPage({super.key, required this.title});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: Text(
          title,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                color: AppColors.creamMuted,
                fontWeight: FontWeight.w600,
              ),
        ),
      ),
    );
  }
}
