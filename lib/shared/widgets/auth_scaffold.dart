import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import 'app_card.dart';
import 'app_background.dart';
import 'responsive.dart';

/// Shared layout for login, sign-up and password-reset screens.
class AuthScaffold extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget child;
  final bool showBack;

  const AuthScaffold({
    super.key,
    required this.title,
    required this.subtitle,
    required this.child,
    this.showBack = false,
  });

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    final double width = MediaQuery.sizeOf(context).width;

    // Website: red brand panel on the left, the form on the right.
    if (width >= Breakpoints.split) {
      final double formWidth = width * 0.5 < 560 ? width * 0.5 : 560;
      return Scaffold(
        backgroundColor: AppColors.white,
        body: Row(
          children: [
            Expanded(
              child: Container(
                color: AppColors.red,
                padding: const EdgeInsets.fromLTRB(48, 40, 48, 40),
                child: SafeArea(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: AppColors.onRed,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(Icons.add_rounded, color: AppColors.red, size: 30),
                          ),
                          const SizedBox(width: 12),
                          Text('MediConnect',
                              style: t.titleLarge?.copyWith(color: AppColors.onRed, fontWeight: FontWeight.w700)),
                        ],
                      ),
                      const Spacer(),
                      Text(
                        title,
                        style: t.displayMedium?.copyWith(
                          color: AppColors.onRed,
                          fontWeight: FontWeight.w300,
                          height: 1.1,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        subtitle,
                        style: t.titleMedium?.copyWith(color: AppColors.onRed.withValues(alpha: 0.9)),
                      ),
                      const Spacer(),
                      Text(
                        'Book your doctor. Skip the waiting room.',
                        style: t.bodyMedium?.copyWith(color: AppColors.onRed.withValues(alpha: 0.85)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            SizedBox(
              width: formWidth,
              child: SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(32, 32, 32, 32),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (showBack)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: IconButton(
                              onPressed: () => Navigator.of(context).maybePop(),
                              icon: const Icon(Icons.arrow_back_rounded, color: AppColors.ink),
                            ),
                          ),
                        AppCard(child: child),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(24, showBack ? 8 : 40, 24, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (showBack)
                  IconButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(
                      Icons.arrow_back_rounded,
                      color: AppColors.ink,
                    ),
                  ),
                Text(
                  'MEDICONNECT',
                  style: t.labelSmall?.copyWith(
                    color: AppColors.red,
                    letterSpacing: 2,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  title,
                  style: t.displaySmall?.copyWith(
                    color: AppColors.ink,
                    fontWeight: FontWeight.w300,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  subtitle,
                  style: t.bodyMedium?.copyWith(color: AppColors.inkMuted),
                ),
                const SizedBox(height: 28),
                AppCard(child: child),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
