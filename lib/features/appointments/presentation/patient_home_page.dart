import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_utils.dart';
import '../../../shared/widgets/coral_button.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../auth/data/auth_service.dart';
import '../../shell/shell_navigation.dart';
import '../data/appointment.dart';
import '../data/appointment_repository.dart';

/// Patient Home: greeting plus today's current appointment and token.
class PatientHomePage extends StatelessWidget {
  const PatientHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final user = AuthService.instance.currentUser;
    if (user == null) return const SizedBox.shrink();
    final TextTheme t = Theme.of(context).textTheme;
    final String first = (user.displayName ?? '').trim().split(' ').first;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 120),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              first.isEmpty ? 'HELLO' : 'HELLO, ${first.toUpperCase()}',
              style: t.labelSmall?.copyWith(
                color: AppColors.coral,
                letterSpacing: 2,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Skip the\nwaiting room.',
              style: t.displaySmall?.copyWith(
                color: AppColors.cream,
                fontWeight: FontWeight.w300,
                height: 1.1,
              ),
            ),
            const SizedBox(height: 24),
            StreamBuilder<List<Appointment>>(
              stream: AppointmentRepository.instance.watchForPatient(user.uid),
              builder: (BuildContext context, AsyncSnapshot<List<Appointment>> snap) {
                if (snap.hasError) {
                  return const Text(
                    'Could not load your appointments. Check your internet and the Firestore rules.',
                    style: TextStyle(color: AppColors.danger),
                  );
                }
                if (!snap.hasData) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: CircularProgressIndicator(color: AppColors.coral),
                    ),
                  );
                }

                final String today = todayKey();
                final List<Appointment> todays = snap.data!
                    .where((Appointment a) => a.date == today)
                    .toList()
                  ..sort(
                    (Appointment a, Appointment b) =>
                        b.sortTime.compareTo(a.sortTime),
                  );

                if (todays.isEmpty) return const _NoAppointmentCard();

                final Appointment latest = todays.first;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _CurrentAppointmentCard(appointment: latest),
                    if (!latest.isActive) ...[
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: CoralButton(
                          label: 'Book another',
                          icon: Icons.search_rounded,
                          onPressed: () =>
                              ShellNavigation.requestedTab.value = 1,
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _NoAppointmentCard extends StatelessWidget {
  const _NoAppointmentCard();

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;

    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'No appointment today',
            style: t.titleMedium?.copyWith(
              color: AppColors.cream,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Find a doctor, send a request, and get your token on your phone.',
            style: t.bodySmall?.copyWith(color: AppColors.creamMuted),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: CoralButton(
              label: 'Find a doctor',
              icon: Icons.arrow_forward_rounded,
              onPressed: () => ShellNavigation.requestedTab.value = 1,
            ),
          ),
        ],
      ),
    );
  }
}

class _CurrentAppointmentCard extends StatefulWidget {
  final Appointment appointment;

  const _CurrentAppointmentCard({required this.appointment});

  @override
  State<_CurrentAppointmentCard> createState() =>
      _CurrentAppointmentCardState();
}

class _CurrentAppointmentCardState extends State<_CurrentAppointmentCard> {
  bool _busy = false;

  String _statusLabel(String status) {
    switch (status) {
      case AppointmentStatus.pending:
        return 'WAITING FOR APPROVAL';
      case AppointmentStatus.accepted:
        return 'CONFIRMED';
      case AppointmentStatus.examining:
        return 'WITH THE DOCTOR';
      case AppointmentStatus.completed:
        return 'COMPLETED';
      case AppointmentStatus.cancelled:
        return 'CANCELLED';
      case AppointmentStatus.declined:
        return 'DECLINED BY DOCTOR';
      default:
        return status.toUpperCase();
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case AppointmentStatus.accepted:
      case AppointmentStatus.examining:
      case AppointmentStatus.completed:
        return AppColors.success;
      case AppointmentStatus.cancelled:
      case AppointmentStatus.declined:
        return AppColors.danger;
      default:
        return AppColors.coral;
    }
  }

  Future<void> _cancel() async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Cancel appointment?'),
        content: const Text('You will lose your place in the queue.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep it'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Cancel appointment'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _busy = true);
    try {
      await AppointmentRepository.instance.cancel(widget.appointment);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AuthService.friendlyError(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final Appointment a = widget.appointment;
    final TextTheme t = Theme.of(context).textTheme;
    final bool canCancel = a.status == AppointmentStatus.pending ||
        a.status == AppointmentStatus.accepted;

    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'CURRENT APPOINTMENT',
                style: t.labelSmall?.copyWith(
                  color: AppColors.creamMuted,
                  letterSpacing: 1.6,
                ),
              ),
              Text(
                a.code,
                style: t.labelSmall?.copyWith(color: AppColors.creamMuted),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            a.doctorName,
            style: t.titleLarge?.copyWith(
              color: AppColors.cream,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            a.doctorSpeciality,
            style: t.bodyMedium?.copyWith(color: AppColors.creamMuted),
          ),
          const SizedBox(height: 14),
          Text(
            _statusLabel(a.status),
            style: t.labelMedium?.copyWith(
              color: _statusColor(a.status),
              letterSpacing: 1.4,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (a.token != null && a.isActive) ...[
            const SizedBox(height: 8),
            const Divider(color: AppColors.glassBorder),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Your token',
                  style: t.bodyMedium?.copyWith(color: AppColors.creamMuted),
                ),
                Text(
                  '#${a.token}',
                  style: t.displaySmall?.copyWith(
                    color: AppColors.coral,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ],
          if (a.status == AppointmentStatus.pending) ...[
            const SizedBox(height: 6),
            Text(
              'The doctor will accept your request soon. Your token appears here.',
              style: t.bodySmall?.copyWith(color: AppColors.creamMuted),
            ),
          ],
          if (canCancel) ...[
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: _busy ? null : _cancel,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.cream,
                  side: const BorderSide(color: AppColors.glassBorder),
                  shape: const StadiumBorder(),
                  minimumSize: const Size.fromHeight(48),
                ),
                child: _busy
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Cancel appointment'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
