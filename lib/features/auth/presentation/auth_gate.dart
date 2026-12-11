import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../core/constants/user_role.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_background.dart';
import '../../admin/admin_panel_page.dart';
import '../../shell/main_shell.dart';
import '../data/auth_service.dart';
import 'login_page.dart';
import 'pending_approval_page.dart';

/// Decides what to show based on role.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: AuthService.instance.authChanges,
      builder: (context, authSnap) {
        if (authSnap.connectionState == ConnectionState.waiting) {
          return const _StatusScreen(message: 'Loading…');
        }
        final User? user = authSnap.data;
        if (user == null) return const LoginPage();

        return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: AuthService.instance.userDoc(user.uid),
          builder: (context, docSnap) {
            if (docSnap.hasError) {
              return _StatusScreen(
                message: AuthService.friendlyError(docSnap.error!),
                showProgress: false,
                showSignOut: true,
              );
            }
            if (!docSnap.hasData || !docSnap.data!.exists) {
              return const _StatusScreen(
                message: 'Setting up your account…',
                showSignOut: true,
              );
            }

            final String? roleStr =
                docSnap.data!.data()?['role'] as String?;
            final UserRole role = UserRoleX.fromString(roleStr);

            switch (role) {
              case UserRole.doctorPending:
                return const PendingApprovalPage();
              case UserRole.admin:
                return const AdminPanelPage();
              default:
                return MainShell(
                  key: ValueKey<String>(user.uid),
                  role: role,
                );
            }
          },
        );
      },
    );
  }
}

class _StatusScreen extends StatelessWidget {
  final String message;
  final bool showProgress;
  final bool showSignOut;

  const _StatusScreen({
    required this.message,
    this.showProgress = true,
    this.showSignOut = false,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AppBackground(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (showProgress)
                  const CircularProgressIndicator(color: AppColors.red),
                if (showProgress) const SizedBox(height: 20),
                Text(message,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.inkMuted)),
                if (showSignOut) ...[
                  const SizedBox(height: 16),
                  TextButton(
                    onPressed: () => AuthService.instance.signOut(),
                    child: const Text('Sign out',
                        style: TextStyle(color: AppColors.ink)),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
