import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/visit_palette.dart';
import '../../../shared/widgets/app_card.dart';
import '../data/appointment.dart';
import '../data/appointment_repository.dart';
import '../data/queue_state.dart';

/// Patient's live queue: now serving, own token, progress dots, wait estimate.
class LiveQueueCard extends StatelessWidget {
  final Appointment appointment;

  const LiveQueueCard({super.key, required this.appointment});

  @override
  Widget build(BuildContext context) {
    final int? token = appointment.token;
    if (token == null) return const SizedBox.shrink();

    return StreamBuilder<QueueState>(
      stream: AppointmentRepository.instance.watchQueue(
        appointment.doctorUid,
        appointment.date,
      ),
      builder: (BuildContext context, AsyncSnapshot<QueueState> snap) {
        final TextTheme t = Theme.of(context).textTheme;
        final VisitPalette pal = VisitPalette.of(appointment.isVideo);
        final QueueState q = snap.data ?? QueueState.empty;
        final QueueEstimate e = q.estimateFor(token);
        final bool myTurn =
            appointment.status == AppointmentStatus.examining ||
                q.nowServing == token;

        String message;
        if (snap.hasError) {
          message = 'Live updates are unavailable right now.';
        } else if (myTurn) {
          message = appointment.isVideo
              ? "It's your turn. Answer the doctor's WhatsApp video call."
              : "It's your turn. Please go in.";
        } else if (e.peopleAhead == 0) {
          message = "You're next. Please be ready.";
        } else {
          final String who = e.peopleAhead == 1 ? 'person' : 'people';
          message = '${e.peopleAhead} $who ahead · about ${e.minutes} min';
        }

        return AppCard(
          color: pal.surface,
          borderColor: pal.line,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'LIVE OPD QUEUE',
                    style: t.labelSmall?.copyWith(
                      color: AppColors.inkMuted,
                      letterSpacing: 1.6,
                    ),
                  ),
                  Text(
                    '● LIVE',
                    style: t.labelSmall?.copyWith(
                      color: pal.accent,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Center(
                child: Column(
                  children: [
                    Text(
                      'NOW SERVING',
                      style: t.labelSmall?.copyWith(
                        color: AppColors.inkMuted,
                        letterSpacing: 2,
                      ),
                    ),
                    Text(
                      q.nowServing > 0 ? '${q.nowServing}' : '—',
                      style: t.displayLarge?.copyWith(
                        color: AppColors.ink,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Divider(color: pal.line),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Your OPD token',
                    style: t.bodyMedium?.copyWith(color: AppColors.inkMuted),
                  ),
                  Text(
                    '#$token',
                    style: t.headlineMedium?.copyWith(
                      color: pal.accent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _Dots(token: token, queue: q, accent: pal.accent),
              const SizedBox(height: 12),
              Text(
                message,
                style: t.bodyMedium?.copyWith(
                  color: AppColors.ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                "Estimate based on this doctor's average of ${q.avgMinutes} min per patient.",
                style: t.bodySmall?.copyWith(color: AppColors.inkMuted),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// One dot per token up to yours: done, in the room, yours, or waiting.
class _Dots extends StatelessWidget {
  final int token;
  final QueueState queue;
  final Color accent;

  const _Dots({required this.token, required this.queue, required this.accent});

  @override
  Widget build(BuildContext context) {
    final int start = token > 12 ? token - 11 : 1;
    final List<Widget> dots = <Widget>[];

    for (int n = start; n <= token; n++) {
      Color color;
      double size = 10;
      if (n == token) {
        color = accent;
        size = 14;
      } else if (n == queue.nowServing) {
        color = AppColors.ink;
      } else if (n <= queue.servedUpTo) {
        color = AppColors.success;
      } else {
        color = AppColors.line;
      }
      dots.add(
        AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          width: size,
          height: size,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
      );
    }

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: dots,
    );
  }
}
