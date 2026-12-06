import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_utils.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../auth/data/auth_service.dart';
import '../data/appointment.dart';
import '../data/appointment_repository.dart';
import '../../prescriptions/presentation/prescription_page.dart';

/// Doctor's Appointments tab: queue control (now serving), today's requests
/// (first come, first served) and the accepted queue with token numbers.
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
            final List<Appointment> all = snap.data!;
            final String today = todayKey();
            final List<Appointment> todays =
                all.where((Appointment a) => a.date == today).toList();

            final List<Appointment> pending = todays
                .where((Appointment a) => a.status == AppointmentStatus.pending)
                .toList()
              ..sort(
                (Appointment a, Appointment b) =>
                    a.sortTime.compareTo(b.sortTime),
              );

            final List<Appointment> waiting = todays
                .where((Appointment a) => a.status == AppointmentStatus.accepted)
                .toList()
              ..sort(
                (Appointment a, Appointment b) =>
                    (a.token ?? 0).compareTo(b.token ?? 0),
              );

            final List<Appointment> inRoom = todays
                .where((Appointment a) => a.status == AppointmentStatus.examining)
                .toList();
            final Appointment? current = inRoom.isEmpty ? null : inRoom.first;

            body = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _NowServingCard(
                  doctorUid: user.uid,
                  date: today,
                  current: current,
                  next: waiting.isEmpty ? null : waiting.first,
                  allAppointments: all,
                ),
                const SizedBox(height: 24),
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
                _SectionTitle('In the queue (${waiting.length})'),
                if (waiting.isEmpty)
                  const _EmptyText('Accepted patients appear here with their token.')
                else
                  ...waiting.map(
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

/// Queue control: who is in the room and the button that calls the next one.
class _NowServingCard extends StatefulWidget {
  final String doctorUid;
  final String date;
  final Appointment? current;
  final Appointment? next;
  final List<Appointment> allAppointments;

  const _NowServingCard({
    required this.doctorUid,
    required this.date,
    required this.current,
    required this.next,
    required this.allAppointments,
  });

  @override
  State<_NowServingCard> createState() => _NowServingCardState();
}

class _NowServingCardState extends State<_NowServingCard> {
  bool _busy = false;

  Future<void> _advance({required bool callNext}) async {
    setState(() => _busy = true);
    try {
      await AppointmentRepository.instance.advanceQueue(
        doctorUid: widget.doctorUid,
        date: widget.date,
        current: widget.current,
        next: callNext ? widget.next : null,
        avgMinutes: averageConsultMinutes(
          widget.allAppointments,
          finishing: widget.current,
        ),
      );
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

  Widget _primary(String label, VoidCallback? onPressed) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: _busy ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.coral,
          foregroundColor: AppColors.navy,
          disabledBackgroundColor: const Color(0x66FF6B5B),
          disabledForegroundColor: AppColors.navy,
          shape: const StadiumBorder(),
          minimumSize: const Size.fromHeight(50),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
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
            : Text(label),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    final Appointment? current = widget.current;
    final Appointment? next = widget.next;
    final int avg = averageConsultMinutes(widget.allAppointments);

    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'NOW SERVING',
                style: t.labelSmall?.copyWith(
                  color: AppColors.creamMuted,
                  letterSpacing: 1.6,
                ),
              ),
              Text(
                '● LIVE',
                style: t.labelSmall?.copyWith(
                  color: AppColors.coral,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (current != null)
            Row(
              children: [
                Text(
                  '#${current.token ?? '-'}',
                  style: t.displaySmall?.copyWith(
                    color: AppColors.cream,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        current.patientName,
                        style: t.titleMedium?.copyWith(
                          color: AppColors.cream,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        current.issue,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: t.bodySmall?.copyWith(color: AppColors.creamMuted),
                      ),
                    ],
                  ),
                ),
              ],
            )
          else
            Text(
              'No one is in the consultation room.',
              style: t.bodyMedium?.copyWith(color: AppColors.creamMuted),
            ),
          const SizedBox(height: 16),
          if (current != null) ...[
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _busy
                    ? null
                    : () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => PrescriptionPage(appointment: current),
                          ),
                        ),
                icon: const Icon(Icons.edit_note_rounded),
                label: const Text('Write prescription'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.coral,
                  side: const BorderSide(color: AppColors.coral),
                  shape: const StadiumBorder(),
                  minimumSize: const Size.fromHeight(50),
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
          if (current != null && next != null) ...[
            _primary('Finish & call next (#${next.token ?? '-'})', () => _advance(callNext: true)),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _busy ? null : () => _advance(callNext: false),
              child: const Text(
                'Finish only',
                style: TextStyle(color: AppColors.cream),
              ),
            ),
          ] else if (current != null)
            _primary('Finish consultation', () => _advance(callNext: false))
          else
            _primary(
              next == null
                  ? 'No patients waiting'
                  : 'Call next patient (#${next.token ?? '-'})',
              next == null ? null : () => _advance(callNext: true),
            ),
          const SizedBox(height: 10),
          Text(
            'Average consultation: $avg min. Patients see wait estimates based on this.',
            style: t.bodySmall?.copyWith(color: AppColors.creamMuted),
          ),
        ],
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
