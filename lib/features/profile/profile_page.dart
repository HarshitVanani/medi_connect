import 'package:flutter/material.dart';

import '../../core/constants/user_role.dart';
import '../../core/theme/app_colors.dart';
import '../../shared/widgets/glass_card.dart';
import '../auth/data/auth_service.dart';

/// Basic profile tab with sign out. Extended later (photo, speciality, etc.).
class ProfilePage extends StatelessWidget {
  final UserRole role;

  const ProfilePage({super.key, required this.role});

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    final user = AuthService.instance.currentUser;
    final String name = (user?.displayName ?? '').trim();
    final String email = user?.email ?? '';
    final String initial = name.isNotEmpty ? name[0].toUpperCase() : '?';

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 120),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Profile',
              style: t.displaySmall?.copyWith(
                color: AppColors.cream,
                fontWeight: FontWeight.w300,
              ),
            ),
            const SizedBox(height: 24),
            GlassCard(
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 30,
                    backgroundColor: AppColors.coral,
                    child: Text(
                      initial,
                      style: const TextStyle(
                        color: AppColors.navy,
                        fontSize: 24,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name.isEmpty ? 'Your name' : name,
                          style: t.titleMedium?.copyWith(
                            color: AppColors.cream,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          email,
                          style: t.bodySmall?.copyWith(color: AppColors.creamMuted),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          role.label.toUpperCase(),
                          style: t.labelSmall?.copyWith(
                            color: AppColors.coral,
                            letterSpacing: 1.6,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              onPressed: () => AuthService.instance.signOut(),
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Sign out'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.cream,
                side: const BorderSide(color: AppColors.glassBorder),
                shape: const StadiumBorder(),
                minimumSize: const Size.fromHeight(52),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
