import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../shared/widgets/coral_button.dart';
import '../../shared/widgets/glass_card.dart';

/// Temporary page to preview the design. Replaced by the real patient home later.
/// The gradient background is provided by MainShell, not by this page.
class DesignPreviewPage extends StatelessWidget {
  const DesignPreviewPage({super.key});

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 120),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Skip the\nwaiting room.',
              style: t.displaySmall?.copyWith(
                color: AppColors.cream,
                fontWeight: FontWeight.w300,
                height: 1.1,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Book a token, track the queue live, and get your prescription on your phone.',
              style: t.bodyMedium?.copyWith(color: AppColors.creamMuted),
            ),
            const SizedBox(height: 28),
            GlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'NOW SERVING',
                        style: t.labelSmall?.copyWith(
                          color: AppColors.creamMuted,
                          letterSpacing: 1.6,
                        ),
                      ),
                      Text(
                        '● LIVE',
                        style: t.labelSmall?.copyWith(
                          color: AppColors.coral,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    '12',
                    style: t.displayLarge?.copyWith(
                      color: AppColors.cream,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Divider(color: AppColors.glassBorder),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Your token',
                        style: t.bodyMedium?.copyWith(color: AppColors.creamMuted),
                      ),
                      Text(
                        '#14',
                        style: t.headlineSmall?.copyWith(
                          color: AppColors.coral,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '2 patients ahead · about 14 min',
                    style: t.bodySmall?.copyWith(color: AppColors.creamMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            CoralButton(
              label: 'Book appointment',
              icon: Icons.arrow_forward_rounded,
              onPressed: () {},
            ),
          ],
        ),
      ),
    );
  }
}
