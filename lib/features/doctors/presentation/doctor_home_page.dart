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

/// Doctor Home: today at a glance.
class DoctorHomePage extends StatelessWidget {
  const DoctorHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final user = AuthService.instance.currentUser;
    if (user == null) return const SizedBox.shrink();
    final TextTheme t = Theme.of(context).textTheme;
    final String name = (user.displayName ?? '').trim();
    final String initial = name.isNotEmpty ? name[0].toUpperCase() : '?';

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
                  'Today at a glance',
                  style: t.titleLarge?.copyWith(
                    color: AppColors.ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(child: _Stat(value: waiting, label: 'Waiting for approval')),
                    const SizedBox(width: 12),
                    Expanded(child: _Stat(value: queue, label: 'In the queue')),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(child: _Stat(value: done, label: 'Completed today')),
                    const SizedBox(width: 12),
                    Expanded(child: _Stat(value: videoToday, label: 'Video visits')),
                  ],
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: PrimaryButton(
                    label: 'Open appointments',
                    icon: Icons.arrow_forward_rounded,
                    onPressed: () => ShellNavigation.requestedTab.value = 1,
                  ),
                ),
              ],
            );
          },
        ),
      ),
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
