import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../core/constants/user_role.dart';
import '../../core/theme/app_colors.dart';
import '../../shared/widgets/app_card.dart';
import '../account/delete_account.dart';
import '../auth/data/auth_service.dart';
import '../reports/presentation/patient_documents_page.dart';
import 'patient_details.dart';
import '../../shared/widgets/responsive.dart';

/// Basic profile tab with sign out. Extended later (photo, speciality, etc.).
class ProfilePage extends StatelessWidget {
  final UserRole role;

  const ProfilePage({super.key, required this.role});

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    final user = AuthService.instance.currentUser;
    if (user == null) return const SizedBox.shrink();
    final String email = user.email ?? '';

    // Name comes live from the users doc, so an edit shows here at once.
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: AuthService.instance.userDoc(user.uid),
      builder: (BuildContext context, AsyncSnapshot<DocumentSnapshot<Map<String, dynamic>>> snap) {
    final String docName = ((snap.data?.data()?['name'] as String?) ?? '').trim();
    final String name = docName.isNotEmpty ? docName : (user.displayName ?? '').trim();
    final String initial = name.isNotEmpty ? name[0].toUpperCase() : '?';

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 120),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'My health',
              style: t.displaySmall?.copyWith(
                color: AppColors.ink,
                fontWeight: FontWeight.w300,
              ),
            ),
            const SizedBox(height: 24),
            AppCard(
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 30,
                    backgroundColor: AppColors.red,
                    child: Text(
                      initial,
                      style: const TextStyle(
                        color: AppColors.onRed,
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
                            color: AppColors.ink,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          email,
                          style: t.bodySmall?.copyWith(color: AppColors.inkMuted),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          role.label.toUpperCase(),
                          style: t.labelSmall?.copyWith(
                            color: AppColors.red,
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
            if (role == UserRole.patient) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push(AppRoute<void>(
                  builder: (_) => const EditPatientDetailsPage(),
                )),
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Edit details'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.red,
                  side: const BorderSide(color: AppColors.line),
                  shape: const StadiumBorder(),
                  minimumSize: const Size.fromHeight(48),
                ),
              ),
              const SizedBox(height: 16),
              const _DocumentsTile(),
            ],
            const SizedBox(height: 24),
            OutlinedButton.icon(
              onPressed: () => AuthService.instance.signOut(),
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Sign out'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.ink,
                side: const BorderSide(color: AppColors.line),
                shape: const StadiumBorder(),
                minimumSize: const Size.fromHeight(52),
              ),
            ),
            const SizedBox(height: 8),
            DeleteAccountButton(isDoctor: role == UserRole.doctor),
          ],
        ),
      ),
    );
      },
    );
  }
}

/// My Health → Documents: upload and keep reports, X-rays and scans.
class _DocumentsTile extends StatelessWidget {
  const _DocumentsTile();

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () => Navigator.of(context).push(AppRoute<void>(
          builder: (_) => const PatientDocumentsPage(),
        )),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppColors.line),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: const BoxDecoration(
                  color: AppColors.creamDeep,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.folder_copy_outlined, color: AppColors.red),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Documents',
                      style: t.titleMedium?.copyWith(
                        color: AppColors.ink,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      'Upload and keep your reports, X-rays and scans',
                      style: t.bodySmall?.copyWith(color: AppColors.inkMuted),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppColors.inkMuted),
            ],
          ),
        ),
      ),
    );
  }
}
