import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../data/appointment.dart';
import '../data/appointment_repository.dart';
import '../../../core/utils/date_utils.dart';
import '../data/queue_state.dart';
import 'urgent_sheet.dart';

/// On the patient's appointment card: where they stand and what happened.
/// Request number + time, requests ahead, decline reason, priority,
/// urgent-flag status, and "an urgent case was seen first" notices.
class AppointmentFairnessInfo extends StatelessWidget {
  final Appointment appointment;

  const AppointmentFairnessInfo({super.key, required this.appointment});

  String _clock(DateTime? d) {
    if (d == null) return '';
    final int h12 = d.hour % 12 == 0 ? 12 : d.hour % 12;
    return '$h12:${d.minute.toString().padLeft(2, '0')} ${d.hour >= 12 ? 'PM' : 'AM'}';
  }

  @override
  Widget build(BuildContext context) {
    final Appointment a = appointment;
    final TextTheme t = Theme.of(context).textTheme;
    final bool open = a.status == AppointmentStatus.pending ||
        a.status == AppointmentStatus.accepted;

    Widget line(IconData icon, String text, {Color color = AppColors.inkMuted, bool bold = false}) {
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                style: t.bodySmall?.copyWith(
                  color: color == AppColors.inkMuted ? AppColors.ink : color,
                  fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
                  height: 1.35,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return StreamBuilder<QueueState>(
      stream: AppointmentRepository.instance.watchQueue(a.doctorUid, a.date),
      builder: (BuildContext context, AsyncSnapshot<QueueState> snap) {
        final QueueState q = snap.data ?? QueueState.empty;
        final List<Widget> rows = <Widget>[];

        if (a.isReservedRecheck) {
          final String time = prettyTime(a.recheckTime ?? '');
          rows.add(line(
            Icons.event_available_rounded,
            'Re-checkup confirmed by your doctor — no approval needed. Your slot is '
            '$time. Your token number is given at $time, after patients who booked '
            'before then.',
            color: AppColors.success,
          ));
        }
        if (a.bookingNo != null) {
          rows.add(line(Icons.confirmation_number_outlined,
              'Request #${a.bookingNo} · sent ${_clock(a.createdAt)}'));
        }
        if (a.status == AppointmentStatus.pending && a.bookingNo != null) {
          final int handledBefore =
              q.handledNos.where((int n) => n < a.bookingNo!).length;
          final int raw = a.bookingNo! - 1 - handledBefore;
          final int ahead = raw < 0 ? 0 : raw;
          rows.add(line(
            Icons.people_alt_outlined,
            ahead == 0
                ? 'You are next to be accepted. Requests are accepted strictly in the order they arrived.'
                : 'Up to $ahead ${ahead == 1 ? 'request' : 'requests'} ahead of you. '
                    'Requests are accepted strictly in the order they arrived.',
          ));
        }
        if (a.status == AppointmentStatus.declined &&
            (a.declineReason ?? '').isNotEmpty) {
          rows.add(line(Icons.info_outline_rounded, 'Doctor\'s reason: ${a.declineReason}',
              color: AppColors.danger));
        }
        if (a.priority && open) {
          rows.add(line(Icons.emergency_rounded,
              'The doctor gave you emergency priority. You will be called next.',
              color: AppColors.danger, bold: true));
        } else if (a.urgentSigns.isNotEmpty && open) {
          rows.add(line(
            Icons.warning_amber_rounded,
            a.urgentReview == 'not_urgent'
                ? 'The doctor reviewed your symptoms: not urgent. You keep your place in the queue.'
                : 'Urgent symptoms sent to the doctor. They will review and decide.',
            color: AppColors.danger,
          ));
        }
        if (a.status == AppointmentStatus.accepted && !a.priority && q.priorityCount > 0) {
          rows.add(line(
            Icons.visibility_outlined,
            q.priorityCount == 1
                ? '1 urgent case was given priority today.'
                : '${q.priorityCount} urgent cases were given priority today.',
          ));
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ...rows,
            if (open && a.urgentSigns.isEmpty && !a.priority)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => showUrgentSheet(context, a),
                  icon: const Icon(Icons.warning_amber_rounded, size: 18),
                  label: const Text('Report urgent symptoms'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.danger,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
