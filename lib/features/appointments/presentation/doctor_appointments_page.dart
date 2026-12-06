import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_utils.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../auth/data/auth_service.dart';
import '../data/appointment.dart';
import '../data/appointment_repository.dart';

/// Doctor's Appointments tab: today's requests (first come, first served)
/// and the accepted queue with token numbers.
class DoctorAppointmentsPage extends StatelessWidget {
  const DoctorAppointmentsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final user = AuthService.instance.currentUser;
    if (user == null) return const SizedBox.shrink();
    final TextTheme t = Theme.of(context).textTheme;

    return SafeArea(
      child: StreamBuilder<List<Appointment>>(
        stream: AppointmentRepository.instance.watchForDoctor(user.uid),
        builder: (BuildContext context, AsyncSnapshot<List<Appointment>> snap) {
          Widget body;
          if (snap.hasError) {
            body = const Text(
              'Could not load appointments. Check your internet and the Firestore rules.',
              style: TextStyle(color: AppColors.danger),
            );
          } else if (!snap.hasData) {
            body = const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(color: AppColors.coral),
              ),
            );
          } else {
            final String today = todayKey();
            final List<Appointment> todays = snap.data!
                .where((Appointment a) => a.date == today)
                .toList();

            final List<Appointment> pending = todays
                .where((Appointment a) => a.status == AppointmentStatus.pending)
                .toList()
              ..sort(
                (Appointment a, Appointment b) =>
                    a.sortTime.compareTo(b.sortTime),
              );

            final List<Appointment> queue = todays
                .where(
                  (Appointment a) =>
                      a.status == AppointmentStatus.accepted ||
                      a.status == AppointmentStatus.examining,
                )
                .toList()
              ..sort(
                (Appointment a, Appointment b) =>
                    (a.token ?? 0).compareTo(b.token ?? 0),
              );

            body = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _SectionTitle('Waiting for approval (${pending.length})'),
                if (pending.isEmpty)
                  const _EmptyText('No new requests right now.')
                else
                  ...pending.map(
                    (Appointment a) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _RequestCard(appointment: a),
                    ),
                  ),
                const SizedBox(height: 12),
                _SectionTitle('In the queue (${queue.length})'),
                if (queue.isEmpty)
                  const _EmptyText('Accepted patients appear here with their token.')
                else
                  ...queue.map(
                    (Appointment a) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _QueueCard(appointment: a),
                    ),
                  ),
              ],
            );
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 120),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Today's\nappointments.",
                  style: t.displaySmall?.copyWith(
                    color: AppColors.cream,
                    fontWeight: FontWeight.w300,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 24),
                body,
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;

  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        text.toUpperCase(),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: AppColors.coral,
              letterSpacing: 1.6,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}

class _EmptyText extends StatelessWidget {
  final String text;

  const _EmptyText(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(text, style: const TextStyle(color: AppColors.creamMuted));
  }
}

class _RequestCard extends StatefulWidget {
  final Appointment appointment;

  const _RequestCard({required this.appointment});

  @override
  State<_RequestCard> createState() => _RequestCardState();
}

class _RequestCardState extends State<_RequestCard> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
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

    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            a.patientName,
            style: t.titleMedium?.copyWith(
              color: AppColors.cream,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '${a.contact} · ${a.city}',
            style: t.bodySmall?.copyWith(color: AppColors.creamMuted),
          ),
          const SizedBox(height: 10),
          Text(a.issue, style: t.bodyMedium?.copyWith(color: AppColors.cream)),
          if (a.previousVisit) ...[
            const SizedBox(height: 6),
            Text(
              a.previousDoctor.isEmpty
                  ? 'Visited before'
                  : 'Visited before: ${a.previousDoctor}',
              style: t.bodySmall?.copyWith(color: AppColors.creamMuted),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _busy
                      ? null
                      : () => _run(
                            () => AppointmentRepository.instance.decline(a),
                          ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.cream,
                    side: const BorderSide(color: AppColors.glassBorder),
                    shape: const StadiumBorder(),
                    minimumSize: const Size.fromHeight(46),
                  ),
                  child: const Text('Decline'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: _busy
                      ? null
                      : () => _run(
                            () => AppointmentRepository.instance.accept(a),
                          ),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.coral,
                    foregroundColor: AppColors.navy,
                    disabledBackgroundColor: const Color(0x99FF6B5B),
                    disabledForegroundColor: AppColors.navy,
                    shape: const StadiumBorder(),
                    minimumSize: const Size.fromHeight(46),
                    textStyle: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  child: _busy
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.navy,
                          ),
                        )
                      : const Text('Accept'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _QueueCard extends StatelessWidget {
  final Appointment appointment;

  const _QueueCard({required this.appointment});

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    final Appointment a = appointment;

    return GlassCard(
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.coral, width: 1.5),
            ),
            child: Text(
              '#${a.token ?? '-'}',
              style: t.titleMedium?.copyWith(
                color: AppColors.coral,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  a.patientName,
                  style: t.titleMedium?.copyWith(
                    color: AppColors.cream,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  a.issue,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.bodySmall?.copyWith(color: AppColors.creamMuted),
                ),
                Text(
                  a.contact,
                  style: t.bodySmall?.copyWith(color: AppColors.creamMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
