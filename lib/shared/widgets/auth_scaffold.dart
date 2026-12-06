import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import 'glass_card.dart';
import 'hero_background.dart';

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

    return Scaffold(
      body: HeroBackground(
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
                      color: AppColors.cream,
                    ),
                  ),
                Text(
                  'MEDICONNECT',
                  style: t.labelSmall?.copyWith(
                    color: AppColors.coral,
                    letterSpacing: 2,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  title,
                  style: t.displaySmall?.copyWith(
                    color: AppColors.cream,
                    fontWeight: FontWeight.w300,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  subtitle,
                  style: t.bodyMedium?.copyWith(color: AppColors.creamMuted),
                ),
                const SizedBox(height: 28),
                GlassCard(child: child),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
