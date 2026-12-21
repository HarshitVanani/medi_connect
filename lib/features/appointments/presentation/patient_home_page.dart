import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/visit_palette.dart';
import '../../../core/utils/date_utils.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../auth/data/auth_service.dart';
import '../../home/book_appointment_card.dart';
import '../../home/clinics_section.dart';
import '../../home/concerns_section.dart';
import '../../home/recheckup_section.dart';
import '../../reports/presentation/report_widgets.dart';
import '../../shell/shell_navigation.dart';
import '../data/appointment.dart';
import '../data/appointment_repository.dart';
import 'live_queue_card.dart';
import 'fairness_info.dart';
import 'visit_badge.dart';

/// Patient home dashboard, top to bottom: name, book a visit, today's queue,
/// re-checkup countdown, top concerns, clinics near you.
class PatientHomePage extends StatelessWidget {
  const PatientHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final user = AuthService.instance.currentUser;
    if (user == null) return const SizedBox.shrink();
    final TextTheme t = Theme.of(context).textTheme;

    // Name comes live from the users doc, so an edit in My Health shows here at once.
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: AuthService.instance.userDoc(user.uid),
      builder: (BuildContext context, AsyncSnapshot<DocumentSnapshot<Map<String, dynamic>>> userSnap) {
    final String docName = ((userSnap.data?.data()?['name'] as String?) ?? '').trim();
    final String name = docName.isNotEmpty ? docName : (user.displayName ?? '').trim();
    final String initial = name.isNotEmpty ? name[0].toUpperCase() : '?';

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 130),
        child: StreamBuilder<List<Appointment>>(
          stream: AppointmentRepository.instance.watchForPatient(user.uid),
          builder: (BuildContext context, AsyncSnapshot<List<Appointment>> snap) {
            final List<Appointment> all = snap.data ?? <Appointment>[];
            final String today = todayKey();

            // Waiting / booked appointments for today AND later days
            // (e.g. an auto-booked re-checkup tomorrow), soonest first.
            final List<Appointment> upcoming = all
                .where((Appointment a) =>
                    a.isActive && a.date.compareTo(today) >= 0)
                .toList()
              ..sort((Appointment a, Appointment b) {
                final int d = a.date.compareTo(b.date);
                return d != 0 ? d : Appointment.byArrival(a, b);
              });

            // If nothing is waiting, show today's latest visit (e.g. completed).
            final List<Appointment> todays = all
                .where((Appointment a) => a.date == today)
                .toList()
              ..sort(
                (Appointment a, Appointment b) => b.sortTime.compareTo(a.sortTime),
              );
            final List<Appointment> shown = upcoming.isNotEmpty
                ? upcoming.take(3).toList()
                : (todays.isEmpty ? <Appointment>[] : <Appointment>[todays.first]);

            // The city from the patient's most recent booking (for clinics).
            final List<Appointment> byRecent = List<Appointment>.from(all)
              ..sort(
                (Appointment a, Appointment b) => b.sortTime.compareTo(a.sortTime),
              );
            String? city;
            for (final Appointment a in byRecent) {
              if (a.city.trim().isNotEmpty) {
                city = a.city.trim();
                break;
              }
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Logged-in user's name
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
                            'Hello,',
                            style: t.bodySmall?.copyWith(color: AppColors.inkMuted),
                          ),
                          Text(
                            name.isEmpty ? 'Welcome' : name,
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

                // 2. Book an appointment
                const BookAppointmentCard(),
                const SizedBox(height: 24),

                // 3. Today's queue and upcoming appointments
                for (final Appointment latest in shown) ...[
                  _CurrentAppointmentCard(appointment: latest),
                  if (latest.date == today &&
                      latest.token != null &&
                      (latest.status == AppointmentStatus.accepted ||
                          latest.status == AppointmentStatus.examining)) ...[
                    const SizedBox(height: 16),
                    LiveQueueCard(appointment: latest),
                  ],
                  const SizedBox(height: 16),
                ],
                if (shown.isNotEmpty) ...[
                  if (upcoming.isEmpty) ...[
                    SizedBox(
                      width: double.infinity,
                      child: PrimaryButton(
                        label: 'Book another',
                        icon: Icons.search_rounded,
                        onPressed: () => ShellNavigation.requestedTab.value = 1,
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                ],

                // 4. Re-checkup countdown (only when the doctor set one)
                const RecheckupSection(),

                // 5. Choose from top concerns
                const ConcernsSection(),
                const SizedBox(height: 28),

                // 6. Clinics near you
                ClinicsSection(city: city),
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

class _CurrentAppointmentCard extends StatefulWidget {
  final Appointment appointment;

  const _CurrentAppointmentCard({required this.appointment});

  @override
  State<_CurrentAppointmentCard> createState() =>
      _CurrentAppointmentCardState();
}

class _CurrentAppointmentCardState extends State<_CurrentAppointmentCard> {
  bool _busy = false;

  /// "TODAY", "TOMORROW · 9 DEC", "UPCOMING · 12 DEC", plus re-checkup info.
  String _headerLabel(Appointment a) {
    final DateTime now = DateTime.now();
    final String today = dateKey(now);
    final String tomorrow = dateKey(now.add(const Duration(days: 1)));
    String when;
    if (a.date == today) {
      when = "TODAY'S APPOINTMENT";
    } else if (a.date == tomorrow) {
      when = 'TOMORROW · ${prettyDate(a.date).toUpperCase()}';
    } else if (a.date.compareTo(today) > 0) {
      when = 'UPCOMING · ${prettyDate(a.date).toUpperCase()}';
    } else {
      when = prettyDate(a.date).toUpperCase();
    }
    if (a.recheckOf != null) {
      final String time = (a.recheckTime ?? '').isEmpty ? '' : ', ${prettyTime(a.recheckTime!)}';
      return 'FOLLOW-UP · $when$time';
    }
    return when;
  }

  String _statusLabel(String status) {
    switch (status) {
      case AppointmentStatus.pending:
        return 'WAITING FOR APPROVAL';
      case AppointmentStatus.accepted:
        return 'IN OPD QUEUE';
      case AppointmentStatus.examining:
        return 'IN CONSULTATION';
      case AppointmentStatus.completed:
        return 'COMPLETED';
      case AppointmentStatus.cancelled:
        return 'CANCELLED';
      case AppointmentStatus.declined:
        return 'DECLINED BY DOCTOR';
      case AppointmentStatus.noShow:
        return 'MARKED AS NO-SHOW';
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
      case AppointmentStatus.noShow:
        return AppColors.danger;
      default:
        return AppColors.red;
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
    // No-show appointments are dead — patient must re-book, not cancel.
    final VisitPalette pal = VisitPalette.of(a.isVideo);
    final bool canJoinVideo =
        a.isVideo && a.status == AppointmentStatus.examining;

    return AppCard(
      color: pal.surface,
      borderColor: pal.line,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  _headerLabel(a),
                  style: t.labelSmall?.copyWith(
                    color: a.recheckOf != null ? AppColors.red : AppColors.inkMuted,
                    letterSpacing: 1.6,
                    fontWeight: a.recheckOf != null ? FontWeight.w700 : null,
                  ),
                ),
              ),
              Text(
                a.code,
                style: t.labelSmall?.copyWith(color: AppColors.inkMuted),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            a.doctorName,
            style: t.titleLarge?.copyWith(
              color: AppColors.ink,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            a.doctorSpeciality,
            style: t.bodyMedium?.copyWith(color: AppColors.inkMuted),
          ),
          const SizedBox(height: 8),
          VisitBadge(video: a.isVideo),
          const SizedBox(height: 10),
          Text(
            a.isReservedRecheck
                ? 'CONFIRMED · SLOT ${prettyTime(a.recheckTime ?? '')}'
                : _statusLabel(a.status),
            style: t.labelMedium?.copyWith(
              color: _statusColor(a.status),
              letterSpacing: 1.4,
              fontWeight: FontWeight.w700,
            ),
          ),
          AppointmentFairnessInfo(appointment: a),
          // Token number badge (shown once accepted into queue)
          if (a.token != null &&
              (a.status == AppointmentStatus.accepted ||
                  a.status == AppointmentStatus.examining)) ...[
            const SizedBox(height: 10),
            _TokenBadge(appointment: a),
          ],
          // Online visit: the doctor has called this patient in.
          if (canJoinVideo) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: pal.line),
              ),
              child: Row(
                children: [
                  Icon(Icons.videocam_rounded, color: pal.accent),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'The doctor is calling you now on WhatsApp video at '
                      '${a.contact}. Please keep WhatsApp open and answer the call.',
                      style: t.bodyMedium?.copyWith(
                        color: AppColors.ink,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ] else if (a.isVideo &&
              a.status == AppointmentStatus.accepted) ...[
            const SizedBox(height: 8),
            Text(
              'This is a video consultation. The doctor will video call you on WhatsApp at ${a.contact} when it is your turn.',
              style: t.bodySmall?.copyWith(color: AppColors.inkMuted),
            ),
          ],
          if (a.status == AppointmentStatus.pending) ...[
            const SizedBox(height: 6),
            Text(
              'The doctor will accept your request soon. Your token number will appear here.',
              style: t.bodySmall?.copyWith(color: AppColors.inkMuted),
            ),
          ],
          if (a.status == AppointmentStatus.noShow) ...[
            const SizedBox(height: 6),
            Text(
              a.noShowReason != null && a.noShowReason!.isNotEmpty
                  ? 'Reason: ${a.noShowReason}'
                  : 'You were marked as no-show by the doctor.',
              style: t.bodySmall?.copyWith(color: AppColors.danger),
            ),
            const SizedBox(height: 4),
            Text(
              'Please book a new appointment.',
              style: t.bodySmall?.copyWith(color: AppColors.inkMuted),
            ),
          ],
          if (a.isActive) ...[
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => openAddReport(context, a, byDoctor: false),
                icon: const Icon(Icons.upload_file_rounded),
                label: const Text('Share a report with the doctor'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: pal.accent,
                  side: BorderSide(color: pal.accent),
                  backgroundColor: AppColors.white,
                  shape: const StadiumBorder(),
                  minimumSize: const Size.fromHeight(48),
                ),
              ),
            ),
          ],
          if (canCancel) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: _busy ? null : _cancel,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.ink,
                  side: const BorderSide(color: AppColors.line),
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

/// Compact inline badge: "Your token #3 · 2 people ahead"
/// Uses the live queue stream to calculate position in real time.
class _TokenBadge extends StatelessWidget {
  final Appointment appointment;

  const _TokenBadge({required this.appointment});

  @override
  Widget build(BuildContext context) {
    final int token = appointment.token!;
    final TextTheme t = Theme.of(context).textTheme;
    final VisitPalette pal = VisitPalette.of(appointment.isVideo);

    return StreamBuilder<dynamic>(
      stream: AppointmentRepository.instance.watchQueue(
        appointment.doctorUid,
        appointment.date,
      ),
      builder: (context, snap) {
        // Build the position label from live queue state.
        String posLabel;
        if (appointment.status == AppointmentStatus.examining) {
          posLabel = appointment.isVideo
              ? "It's your turn — answer the WhatsApp video call"
              : "It's your turn — please go in!";
        } else if (!snap.hasData) {
          posLabel = 'Your OPD token: #$token';
        } else {
          final q = snap.data!;
          final int nowServing = q.nowServing as int;
          final int servedUpTo = q.servedUpTo as int;

          // People ahead = accepted patients with lower token than ours
          // who haven't been called yet.
          final int ahead = token - servedUpTo - 1;
          if (ahead <= 0 || nowServing == token - 1) {
            posLabel = "You're next — please be ready.";
          } else if (ahead == 1) {
            posLabel = '1 person ahead of you';
          } else {
            posLabel = '$ahead people ahead of you';
          }
        }

        return Container(
          padding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: pal.accent.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: pal.accent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '#$token',
                  style: t.titleMedium?.copyWith(
                    color: AppColors.onRed,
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
                      'Your OPD token',
                      style: t.labelSmall?.copyWith(
                        color: AppColors.inkMuted,
                        letterSpacing: 1.3,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      posLabel,
                      style: t.bodyMedium?.copyWith(
                        color: AppColors.ink,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.people_outline_rounded,
                  color: AppColors.inkMuted, size: 20),
            ],
          ),
        );
      },
    );
  }
}
