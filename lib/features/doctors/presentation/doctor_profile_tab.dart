import 'package:flutter/material.dart';

import '../../../core/utils/name_utils.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_utils.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/info_row.dart';
import '../../account/delete_account.dart';
import '../../auth/data/auth_service.dart';
import '../data/doctor.dart';
import '../data/doctor_repository.dart';
import 'doctor_profile_form_page.dart';
import '../../../shared/widgets/responsive.dart';

/// Doctor's own Profile tab: account card, professional details, sign out.
class DoctorProfileTab extends StatelessWidget {
  const DoctorProfileTab({super.key});

  @override
  Widget build(BuildContext context) {
    final user = AuthService.instance.currentUser;
    if (user == null) return const SizedBox.shrink();
    final TextTheme t = Theme.of(context).textTheme;

    return StreamBuilder<Doctor?>(
      stream: DoctorRepository.instance.watchOne(user.uid),
      builder: (BuildContext context, AsyncSnapshot<Doctor?> snap) {
        final Doctor? doctor = snap.data;
        final String accountName = (user.displayName ?? '').trim();
        final String shownName =
            doctor != null ? doctor.displayName : accountName;
        final String initial = doctor != null
            ? doctor.initial
            : (accountName.isNotEmpty ? accountName[0].toUpperCase() : '?');

        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 120),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Practitioner profile',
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
                              shownName.isEmpty ? 'Your name' : withDr(shownName),
                              style: t.titleMedium?.copyWith(
                                color: AppColors.ink,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              doctor != null && doctor.speciality.isNotEmpty
                                  ? doctor.speciality
                                  : (user.email ?? ''),
                              style: t.bodySmall?.copyWith(
                                color: AppColors.inkMuted,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'DOCTOR',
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
                const SizedBox(height: 16),
                if (snap.hasError)
                  const Text(
                    'Could not load your profile. Check your internet and the Firestore rules.',
                    style: TextStyle(color: AppColors.danger),
                  )
                else if (snap.connectionState == ConnectionState.waiting)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: CircularProgressIndicator(color: AppColors.red),
                    ),
                  )
                else if (doctor == null)
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Complete your professional profile',
                          style: t.titleMedium?.copyWith(
                            color: AppColors.ink,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Patients cannot find or book you until your speciality, city and clinic number are added.',
                          style: t.bodySmall?.copyWith(color: AppColors.inkMuted),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: PrimaryButton(
                            label: 'Complete profile',
                            icon: Icons.arrow_forward_rounded,
                            onPressed: () => Navigator.of(context).push(
                              AppRoute<void>(
                                builder: (_) => const DoctorProfileFormPage(),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                else ...[
                  AppCard(
                    child: Column(
                      children: [
                        InfoRow(
                          icon: Icons.local_hospital_outlined,
                          label: 'Speciality',
                          value: doctor.speciality,
                        ),
                        InfoRow(
                          icon: Icons.location_city_outlined,
                          label: 'City',
                          value: doctor.city,
                        ),
                        InfoRow(
                          icon: Icons.place_outlined,
                          label: 'Clinic address',
                          value: doctor.clinicAddress,
                        ),
                        InfoRow(
                          icon: Icons.phone_outlined,
                          label: 'Reception number',
                          value: doctor.phone,
                        ),
                        InfoRow(
                          icon: Icons.schedule_rounded,
                          label: 'OPD hours',
                          value: doctor.hasHours
                              ? '${prettyTime(doctor.openTime)} – ${prettyTime(doctor.closeTime)}'
                              : '',
                        ),
                        InfoRow(
                          icon: Icons.school_outlined,
                          label: 'Degrees',
                          value: doctor.degrees,
                        ),
                        InfoRow(
                          icon: Icons.verified_outlined,
                          label: 'MCI / NMC reg. no.',
                          value: doctor.regNo,
                        ),
                        InfoRow(
                          icon: Icons.account_balance_outlined,
                          label: 'College',
                          value: doctor.college,
                        ),
                        InfoRow(
                          icon: Icons.timeline_rounded,
                          label: 'Experience',
                          value: '${doctor.experienceYears} years',
                        ),
                        InfoRow(
                          icon: Icons.info_outline_rounded,
                          label: 'About',
                          value: doctor.about,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      AppRoute<void>(
                        builder: (_) => DoctorProfileFormPage(existing: doctor),
                      ),
                    ),
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Edit profile'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.ink,
                      side: const BorderSide(color: AppColors.line),
                      shape: const StadiumBorder(),
                      minimumSize: const Size.fromHeight(52),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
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
                const DeleteAccountButton(isDoctor: true),
              ],
            ),
          ),
        );
      },
    );
  }
}
