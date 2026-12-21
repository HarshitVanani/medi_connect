import 'package:flutter/material.dart';

import '../../../core/utils/name_utils.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_utils.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../appointments/data/appointment.dart';
import '../../appointments/data/appointment_repository.dart';
import '../../auth/data/auth_service.dart';
import '../../shell/shell_navigation.dart';
import '../../../shared/widgets/responsive.dart';
import '../data/doctor.dart';
import '../data/doctor_repository.dart';
import 'doctor_analytics_page.dart';

/// Doctor Home: today at a glance.
class DoctorHomePage extends StatelessWidget {
  const DoctorHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final user = AuthService.instance.currentUser;
    if (user == null) return const SizedBox.shrink();
    final TextTheme t = Theme.of(context).textTheme;

    // The name comes live from the doctor profile, so an edit shows here at once.
    return StreamBuilder<Doctor?>(
      stream: DoctorRepository.instance.watchOne(user.uid),
      builder: (BuildContext context, AsyncSnapshot<Doctor?> docSnap) {
    final Doctor? doctor = docSnap.data;
    final String name = (doctor != null && doctor.name.trim().isNotEmpty)
        ? doctor.name.trim()
        : (user.displayName ?? '').trim();
    final String bare = name.replaceFirst(RegExp(r'^dr\.?\s+', caseSensitive: false), '').trim();
    final String initial = bare.isNotEmpty ? bare[0].toUpperCase() : '?';

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 130),
        child: StreamBuilder<List<Appointment>>(
          stream: AppointmentRepository.instance.watchForDoctor(user.uid),
          builder: (BuildContext context, AsyncSnapshot<List<Appointment>> snap) {
            final List<Appointment> all = snap.data ?? <Appointment>[];
            final String today = todayKey();
            final List<Appointment> todays =
                all.where((Appointment a) => a.date == today).toList();

            int count(String status) =>
                todays.where((Appointment a) => a.status == status).length;

            final int waiting = count(AppointmentStatus.pending);
            final int queue = count(AppointmentStatus.accepted) +
                count(AppointmentStatus.examining);
            final int done = count(AppointmentStatus.completed);
            final int videoToday = todays
                .where((Appointment a) => a.isVideo && a.isActive)
                .length;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 26,
                      backgroundColor: AppColors.red,
                      child: Text(
                        initial,
                        style: const TextStyle(
                          color: AppColors.onRed,
                          fontSize: 22,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Welcome back,',
                            style: t.bodySmall?.copyWith(color: AppColors.inkMuted),
                          ),
                          Text(
                            name.isEmpty ? 'Doctor' : withDr(name),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.titleLarge?.copyWith(
                              color: AppColors.ink,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Text(
                  'Today’s OPD',
                  style: t.titleLarge?.copyWith(
                    color: AppColors.ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(child: _Stat(value: waiting, label: 'Pending requests')),
                    const SizedBox(width: 12),
                    Expanded(child: _Stat(value: queue, label: 'In OPD queue')),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(child: _Stat(value: done, label: 'Consultations done')),
                    const SizedBox(width: 12),
                    Expanded(child: _Stat(value: videoToday, label: 'Teleconsultations')),
                  ],
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: PrimaryButton(
                    label: 'Open OPD queue',
                    icon: Icons.arrow_forward_rounded,
                    onPressed: () => ShellNavigation.requestedTab.value = 1,
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      AppRoute<void>(builder: (_) => DoctorAnalyticsPage(doctorUid: user.uid)),
                    ),
                    icon: const Icon(Icons.insights_rounded),
                    label: const Text('Practice analytics'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.red,
                      side: const BorderSide(color: AppColors.red),
                      shape: const StadiumBorder(),
                      minimumSize: const Size.fromHeight(50),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
      },
    );
  }
}

class _Stat extends StatelessWidget {
  final int value;
  final String label;

  const _Stat({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;

    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$value',
            style: t.displaySmall?.copyWith(
              color: AppColors.red,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: t.bodySmall?.copyWith(color: AppColors.inkMuted),
          ),
        ],
      ),
    );
  }
}
