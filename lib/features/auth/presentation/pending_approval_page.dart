import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_background.dart';
import '../data/auth_service.dart';

/// Shown to doctors whose account is awaiting admin approval.
class PendingApprovalPage extends StatelessWidget {
  const PendingApprovalPage({super.key});

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;

    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 100,
                  height: 100,
                  decoration: const BoxDecoration(
                    color: AppColors.creamDeep,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.hourglass_top_rounded,
                      color: AppColors.red, size: 48),
                ),
                const SizedBox(height: 28),
                Text(
                  'Account under review',
                  textAlign: TextAlign.center,
                  style: t.headlineMedium?.copyWith(
                      color: AppColors.ink, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 14),
                Text(
                  'Your doctor account has been submitted and is waiting for administrator approval.\n\n'
                  'You will be able to use MediConnect once an admin verifies your MCI / NMC registration number. '
                  'This usually takes 1–2 business days.',
                  textAlign: TextAlign.center,
                  style: t.bodyMedium?.copyWith(
                      color: AppColors.inkMuted, height: 1.5),
                ),
                const SizedBox(height: 32),
                OutlinedButton.icon(
                  onPressed: () => AuthService.instance.signOut(),
                  icon: const Icon(Icons.logout_rounded),
                  label: const Text('Sign out'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.ink,
                    side: const BorderSide(color: AppColors.line),
                    shape: const StadiumBorder(),
                    minimumSize: const Size(180, 48),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
