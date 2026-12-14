import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/visit_palette.dart';
import '../../../core/utils/date_utils.dart';
import '../../../shared/widgets/app_card.dart';
import '../../auth/data/auth_service.dart';
import '../../prescriptions/data/prescription.dart';
import '../../prescriptions/data/prescription_draft.dart';
import '../../prescriptions/data/prescription_message.dart';
import '../../prescriptions/data/prescription_repository.dart';
import '../../prescriptions/data/rx_issue.dart';
import '../../prescriptions/presentation/prescription_page.dart';
import '../../reports/presentation/doctor_reports_page.dart';
import '../../video/video_call.dart';
import '../data/appointment.dart';
import '../data/appointment_repository.dart';
import 'patient_summary_card.dart';
import 'visit_badge.dart';
import '../../../shared/widgets/responsive.dart';

/// Doctor's Appointments tab.
///
/// BIAS-PROOF QUEUE DESIGN:
/// • Pending requests are shown oldest-first; doctor taps Accept top-to-bottom.
/// • Accepted patients get tokens in strict arrival order (server transaction).
/// • "Start Next Patient" always picks the LOWEST token — doctor can never
///   skip anyone or choose who gets called in.
/// • Doctor can only mark someone as "No-show" (requires 2-min wait), and that
///   patient must re-book. The doctor cannot swap patients around.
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
              'Could not load appointments. Check your internet and Firestore rules.',
              style: TextStyle(color: AppColors.danger),
            );
          } else if (!snap.hasData) {
            body = const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(color: AppColors.red),
              ),
            );
          } else {
            final List<Appointment> all = snap.data!;
            final String today = todayKey();
            final List<Appointment> todays =
                all.where((Appointment a) => a.date == today).toList();

            // Pending: in arrival order (booking number from the server).
            // Only the first one can be accepted.
            final List<Appointment> pending = todays
                .where((a) => a.status == AppointmentStatus.pending)
                .toList()
              ..sort(Appointment.byArrival);

            // Accepted queue: emergency priority first (in the order it was
            // given), then lowest token. "Start next" always takes the top.
            final List<Appointment> waiting = todays
                .where((a) =>
                    a.status == AppointmentStatus.accepted && a.token != null)
                .toList()
              ..sort((a, b) {
                if (a.priority != b.priority) return a.priority ? -1 : 1;
                if (a.priority) {
                  return (a.priorityAt ?? a.sortTime)
                      .compareTo(b.priorityAt ?? b.sortTime);
                }
                return (a.token ?? 0).compareTo(b.token ?? 0);
              });

            // Confirmed re-checkups waiting for their time slot (no token yet).
            final List<Appointment> reserved = todays
                .where((a) => a.isReservedRecheck)
                .toList()
              ..sort((a, b) => (a.slotAt ?? a.sortTime)
                  .compareTo(b.slotAt ?? b.sortTime));

            // Current patient in the room.
            final List<Appointment> inRoom = todays
                .where((a) => a.status == AppointmentStatus.examining)
                .toList();
            final Appointment? current = inRoom.isEmpty ? null : inRoom.first;

            body = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _NowServingCard(
                  doctorUid: user.uid,
                  date: today,
                  current: current,
                  // next is ALWAYS the lowest token — bias-proof.
                  next: waiting.isEmpty ? null : waiting.first,
                  allAppointments: all,
                  reserved: reserved,
                  pending: pending,
                ),
                const SizedBox(height: 24),
                _SectionTitle('New OPD requests (${pending.length})'),
                if (pending.isEmpty)
                  const _EmptyText('No new appointment requests.')
                else ...[
                  const _InfoBanner(
                    'Requests are accepted in the order they arrived (server time). '
                    'Use Emergency priority only for real emergencies — it is recorded.',
                  ),
                  const SizedBox(height: 10),
                  if (pending.length > 1)
                    _AcceptAllButton(pending: pending, reserved: reserved),
                  ...pending.map(
                    (a) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _RequestCard(
                        appointment: a,
                        pendingInOrder: pending,
                        reserved: reserved,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                _SectionTitle('OPD queue (${waiting.length + reserved.length})'),
                if (waiting.isEmpty && reserved.isEmpty)
                  const _EmptyText(
                      'Accepted patients appear here with their OPD token.'),
                ...waiting.map(
                  (a) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _QueueCard(appointment: a),
                  ),
                ),
                ...reserved.map(
                  (a) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _ReservedCard(appointment: a),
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
                    color: AppColors.ink,
                    fontWeight: FontWeight.w300,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'OPD and teleconsultations.',
                  style: t.bodyMedium?.copyWith(color: AppColors.inkMuted),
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

// ─────────────────────────────────────────────────────────────────────────────
// Now Serving Card + 2-min no-show timer
// ─────────────────────────────────────────────────────────────────────────────

class _NowServingCard extends StatefulWidget {
  final String doctorUid;
  final String date;
  final Appointment? current;
  final Appointment? next;
  final List<Appointment> allAppointments;
  final List<Appointment> reserved; // confirmed re-checkups without a token, by slot
  final List<Appointment> pending; // today's requests not yet accepted

  const _NowServingCard({
    required this.doctorUid,
    required this.date,
    required this.current,
    required this.next,
    required this.allAppointments,
    this.reserved = const <Appointment>[],
    this.pending = const <Appointment>[],
  });

  @override
  State<_NowServingCard> createState() => _NowServingCardState();
}

class _NowServingCardState extends State<_NowServingCard> {
  bool _busy = false;

  /// Re-checkups whose reserved time has come, and nobody who booked before
  /// that time is still waiting to be accepted.
  List<Appointment> get _dueRechecks {
    final DateTime now = DateTime.now();
    return widget.reserved.where((Appointment r) {
      final DateTime? slot = r.slotAt;
      if (slot == null || slot.isAfter(now)) return false;
      return !widget.pending.any(
          (Appointment p) => (p.createdAt ?? now).isBefore(slot));
    }).toList();
  }

  /// Who "Start next" will call: the lowest token; if nobody has a token,
  /// a due re-checkup; if none is due, the next re-checkup (called early).
  Appointment? get _target {
    if (widget.next != null) return widget.next;
    final List<Appointment> due = _dueRechecks;
    if (due.isNotEmpty) return due.first;
    return widget.reserved.isEmpty ? null : widget.reserved.first;
  }

  String _who(Appointment a) => a.token != null
      ? '#${a.token}'
      : 'follow-up ${prettyTime(a.recheckTime ?? '')}';
  Timer? _timer;
  int _secondsLeft = 0; // countdown seconds for no-show timer (0 = not running)
  static const int _noShowSeconds = 120; // 2 minutes

  @override
  void didUpdateWidget(_NowServingCard old) {
    super.didUpdateWidget(old);
    // When a new patient is called in, start the 2-min timer.
    final Appointment? curr = widget.current;
    if (curr != null && old.current?.id != curr.id) {
      _startTimer(curr);
    }
    // Clear timer if no one in room.
    if (curr == null && _timer != null) {
      _cancelTimer();
    }
  }

  void _startTimer(Appointment a) {
    _cancelTimer();
    // Calculate elapsed time since calledAt (handles app restarts).
    final DateTime called = a.calledAt ?? DateTime.now();
    final int elapsed = DateTime.now().difference(called).inSeconds;
    final int remaining = _noShowSeconds - elapsed;
    if (remaining <= 0) {
      setState(() => _secondsLeft = 0);
      return;
    }
    setState(() => _secondsLeft = remaining);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        if (_secondsLeft > 0) _secondsLeft--;
      });
    });
  }

  void _cancelTimer() {
    _timer?.cancel();
    _timer = null;
    if (mounted) setState(() => _secondsLeft = 0);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  /// The prescription that finishing will save and send: the unsaved draft
  /// (newest) or the one already saved. Null if no medicine is written yet.
  Future<({Prescription p, bool fromDraft})?> _finalPrescription(
      Appointment a) async {
    final PrescriptionDraft? draft = PrescriptionDrafts.get(a.id);
    if (draft != null && draft.items.isNotEmpty) {
      final Prescription issued = await RxIssue.complete(
          draft.toPrescription(a), a,
          validDays: draft.validDays);
      return (p: issued, fromDraft: true);
    }
    final Prescription? saved = await PrescriptionRepository.instance.get(a.id);
    if (saved != null && saved.items.isNotEmpty) {
      // Older prescriptions saved before Rx codes existed get issued now.
      if (saved.rxCode.isEmpty) {
        return (p: await RxIssue.complete(saved, a), fromDraft: true);
      }
      return (p: saved, fromDraft: false);
    }
    return null;
  }

  void _askForPrescription(Appointment a) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: const Text(
          'Write the Rx first: add at least one medication.'),
      action: SnackBarAction(
        label: 'WRITE',
        onPressed: () => Navigator.of(context).push(AppRoute<void>(
          builder: (_) => PrescriptionPage(appointment: a),
        )),
      ),
    ));
  }

  /// "Finish consultation" / "Finish & call next" / "Start next patient".
  ///
  /// Finishing a patient: needs a prescription with at least 1 medicine,
  /// saves it (Care Plan + Recent), completes the visit, then opens the
  /// patient's WhatsApp with the prescription typed out as a message.
  Future<void> _advance({required bool callNext}) async {
    // Remember who is involved BEFORE the list refreshes.
    final Appointment? finishing = widget.current;
    final Appointment? calling = callNext ? _target : null;
    setState(() => _busy = true);
    try {
      Prescription? toSend;
      if (finishing != null) {
        final ({Prescription p, bool fromDraft})? fin =
            await _finalPrescription(finishing);
        if (fin == null) {
          if (mounted) _askForPrescription(finishing);
          return;
        }
        if (fin.fromDraft) {
          await RxIssue.save(fin.p);
          PrescriptionDrafts.remove(finishing.id);
        }
        final bool alreadySent = await PrescriptionRepository.instance
            .messageAlreadySent(finishing.id);
        if (!alreadySent) toSend = fin.p;
      }

      // Re-checkups whose time has come get their token numbers now
      // (after everyone who booked before their slot).
      if (callNext) {
        final List<Appointment> toNumber = List<Appointment>.from(_dueRechecks);
        if (calling != null &&
            calling.isReservedRecheck &&
            !toNumber.any((Appointment r) => r.id == calling.id)) {
          toNumber.add(calling); // called early: nobody else is waiting
        }
        if (toNumber.isNotEmpty) {
          await AppointmentRepository.instance.assignRecheckTokens(toNumber);
        }
      }

      await AppointmentRepository.instance.advanceQueue(
        doctorUid: widget.doctorUid,
        date: widget.date,
        current: finishing,
        next: calling,
        avgMinutes: averageConsultMinutes(
          widget.allAppointments,
          finishing: finishing,
        ),
      );

      bool openedMessage = false;
      if (toSend != null && finishing != null) {
        try {
          openedMessage = await VideoCall.openWhatsAppWithText(
            finishing.contact,
            prescriptionWhatsAppText(toSend),
          );
          if (openedMessage) {
            await PrescriptionRepository.instance
                .markMessageSent(finishing.id);
          }
        } catch (e) {
          debugPrint('MEDICONNECT ERROR (prescription message): $e');
        }
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(openedMessage
                ? 'Rx saved. Tap Send in WhatsApp to message ${finishing.patientName}.'
                : 'Rx saved, but WhatsApp could not open. Send the PDF from Recent.'),
          ));
        }
      }

      // Online patient called in: open their WhatsApp for the video call,
      // unless WhatsApp is already open for the previous patient's message.
      if (calling != null && calling.isVideo) {
        if (openedMessage) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text('Back from WhatsApp? Tap "Start teleconsultation" '
                  'for #${calling.token ?? '-'} ${calling.patientName}.'),
            ));
          }
        } else {
          await _openWhatsApp(calling);
        }
      }
    } catch (e) {
      debugPrint('MEDICONNECT ERROR (doctor queue): $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AuthService.friendlyError(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openWhatsApp(Appointment a) async {
    bool ok = false;
    try {
      ok = await VideoCall.openWhatsApp(a.contact);
    } catch (e) {
      debugPrint('MEDICONNECT ERROR (whatsapp): $e');
    }
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Could not open WhatsApp. Is it installed on this phone?'),
      ));
    }
  }

  Future<void> _noShow() async {
    final String? reason = await showDialog<String>(
      context: context,
      builder: (ctx) => _NoShowDialog(
        patientName: widget.current?.patientName ?? 'this patient',
      ),
    );
    if (reason == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await AppointmentRepository.instance.markNoShow(
        appointment: widget.current!,
        reason: reason,
        doctorUid: widget.doctorUid,
        date: widget.date,
        avgMinutes: averageConsultMinutes(widget.allAppointments),
      );
      _cancelTimer();
    } catch (e) {
      debugPrint('MEDICONNECT ERROR (doctor queue): $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AuthService.friendlyError(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _primaryBtn(String label, VoidCallback? onPressed,
      {VisitPalette pal = VisitPalette.inPerson, IconData? icon}) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: _busy ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: pal.accent,
          foregroundColor: AppColors.onRed,
          disabledBackgroundColor: pal.accentDisabled,
          disabledForegroundColor: AppColors.onRed,
          shape: const StadiumBorder(),
          minimumSize: const Size.fromHeight(50),
          textStyle:
              const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
        ),
        child: _busy
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.onRed,
                ),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 20),
                    const SizedBox(width: 8),
                  ],
                  Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
                ],
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    final Appointment? current = widget.current;
    final Appointment? next = _target;
    final int avg = averageConsultMinutes(widget.allAppointments);
    // Card colour follows the patient in the room (blue = online).
    final VisitPalette pal = VisitPalette.of(current?.isVideo ?? false);
    // Call-next button colour follows the patient being called.
    final VisitPalette nextPal = VisitPalette.of(next?.isVideo ?? false);

    // Start timer if needed (first build after current arrives).
    if (current != null && _timer == null && _secondsLeft == 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _startTimer(current);
      });
    }

    final bool timerRunning = _secondsLeft > 0;
    final bool canNoShow = current != null && !timerRunning;
    final String timerLabel = timerRunning
        ? '${(_secondsLeft ~/ 60).toString().padLeft(2, '0')}:'
          '${(_secondsLeft % 60).toString().padLeft(2, '0')}'
        : '';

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
                current != null && current.isVideo
                    ? 'IN CONSULTATION · TELECONSULT'
                    : 'IN CONSULTATION',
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
          const SizedBox(height: 12),
          if (current != null) ...[
            Row(
              children: [
                Text(
                  '#${current.token ?? '-'}',
                  style: t.displaySmall?.copyWith(
                    color: current.isVideo ? pal.accent : AppColors.ink,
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
                          color: AppColors.ink,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        current.issue,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style:
                            t.bodySmall?.copyWith(color: AppColors.inkMuted),
                      ),
                    ],
                  ),
                ),
                // 2-min countdown badge
                if (timerRunning)
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: pal.accent.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      timerLabel,
                      style: t.labelMedium?.copyWith(
                        color: pal.accent,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [
                          FontFeature.tabularFigures()
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            if (timerRunning) ...[
              const SizedBox(height: 8),
              Text(
                (current.isVideo
                        ? 'Waiting for the patient to join the teleconsultation. '
                        : 'Waiting for the patient to enter the consultation room. ') +
                'No-show available after '
                '${(_secondsLeft ~/ 60)}:${(_secondsLeft % 60).toString().padLeft(2, '0')}.',
                style: t.bodySmall?.copyWith(color: AppColors.inkMuted),
              ),
            ],
          ] else
            Text(
              'Consultation room is vacant.',
              style: t.bodyMedium?.copyWith(color: AppColors.inkMuted),
            ),
          const SizedBox(height: 16),

          // Online consultation controls
          if (current != null && current.isVideo) ...[
            _primaryBtn(
              'Start teleconsultation',
              () => _openWhatsApp(current),
              pal: pal,
              icon: Icons.videocam_rounded,
            ),
            const SizedBox(height: 6),
            Text(
              'Opens ${current.patientName}\'s WhatsApp (${current.contact}). '
              'Tap the video icon at the top of the chat to start the call.',
              style: t.bodySmall?.copyWith(color: AppColors.inkMuted),
            ),
            const SizedBox(height: 10),
          ],
          // Who this patient is + their earlier visits with this doctor.
          if (current != null) ...[
            PatientSummaryCard(appointment: current, accent: pal.accent),
            const SizedBox(height: 12),
          ],
          // Write Prescription (only while examining)
          if (current != null) ...[
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _busy
                    ? null
                    : () => Navigator.of(context).push(
                          AppRoute<void>(
                            builder: (_) =>
                                PrescriptionPage(appointment: current),
                          ),
                        ),
                icon: const Icon(Icons.edit_note_rounded),
                label: const Text('Write Rx'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: pal.accent,
                  side: BorderSide(color: pal.accent),
                  backgroundColor: AppColors.white,
                  shape: const StadiumBorder(),
                  minimumSize: const Size.fromHeight(50),
                ),
              ),
            ),
            const SizedBox(height: 10),
            PatientReportsButton(appointment: current, accent: pal.accent),
            const SizedBox(height: 10),
          ],

          // Primary action button
          if (current != null && next != null)
            _primaryBtn(
              'Complete & call next (${_who(next)})',
              () => _advance(callNext: true),
              pal: nextPal,
              icon: next.isVideo ? Icons.videocam_rounded : null,
            )
          else if (current != null)
            _primaryBtn('Complete consultation', () => _advance(callNext: false),
                pal: pal)
          else
            _primaryBtn(
              next == null
                  ? 'No patients in the OPD queue'
                  : 'Call next patient (${_who(next)})',
              next == null ? null : () => _advance(callNext: true),
              pal: nextPal,
              icon: (next?.isVideo ?? false) ? Icons.videocam_rounded : null,
            ),

          // No-show button (only enabled after 2-min timer)
          if (current != null) ...[
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: (canNoShow && !_busy) ? _noShow : null,
                icon: const Icon(Icons.person_off_outlined),
                label: Text(
                  timerRunning
                      ? 'No-show (wait $timerLabel)'
                      : 'Mark as no-show',
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.danger,
                  disabledForegroundColor:
                      AppColors.inkMuted.withValues(alpha: 0.5),
                  side: BorderSide(
                    color: canNoShow ? AppColors.danger : AppColors.line,
                  ),
                  shape: const StadiumBorder(),
                  minimumSize: const Size.fromHeight(48),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              timerRunning
                  ? 'No-show becomes available after 2 minutes. Patient will need to re-book.'
                  : 'Patient did not show up. They will need to re-book.',
              style: t.bodySmall?.copyWith(color: AppColors.inkMuted),
            ),
          ],

          const SizedBox(height: 10),
          Text(
            'Mean consultation time: $avg min · patients’ wait estimates use this.',
            style: t.bodySmall?.copyWith(color: AppColors.inkMuted),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// No-show reason dialog
// ─────────────────────────────────────────────────────────────────────────────

class _NoShowDialog extends StatefulWidget {
  final String patientName;

  const _NoShowDialog({required this.patientName});

  @override
  State<_NoShowDialog> createState() => _NoShowDialogState();
}

class _NoShowDialogState extends State<_NoShowDialog> {
  String _selected = 'Patient did not enter after being called.';
  final List<String> _reasons = [
    'Patient did not enter after being called.',
    'Patient left the clinic before their turn.',
    'Patient did not respond to multiple calls.',
    'Other',
  ];
  final TextEditingController _other = TextEditingController();

  @override
  void dispose() {
    _other.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    return AlertDialog(
      title: Text('Mark ${widget.patientName} as no-show?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'The patient will need to re-book. Select a reason:',
              style: t.bodySmall?.copyWith(color: AppColors.inkMuted),
            ),
            const SizedBox(height: 12),
            ..._reasons.map(
              (r) => RadioListTile<String>(
                value: r,
                groupValue: _selected,
                title: Text(r, style: t.bodySmall),
                contentPadding: EdgeInsets.zero,
                onChanged: (v) => setState(() => _selected = v!),
                activeColor: AppColors.red,
              ),
            ),
            if (_selected == 'Other') ...[
              const SizedBox(height: 8),
              TextField(
                controller: _other,
                decoration: const InputDecoration(
                  hintText: 'Enter reason…',
                  border: OutlineInputBorder(),
                  contentPadding:
                      EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
                maxLines: 2,
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel',
              style: TextStyle(color: AppColors.inkMuted)),
        ),
        FilledButton(
          onPressed: () {
            final reason =
                _selected == 'Other' ? _other.text.trim() : _selected;
            if (reason.isEmpty) return;
            Navigator.pop(context, reason);
          },
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.danger,
            foregroundColor: Colors.white,
            shape: const StadiumBorder(),
          ),
          child: const Text('Confirm No-show'),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Reason dialog (decline / emergency priority)
// ─────────────────────────────────────────────────────────────────────────────

const List<String> _declineReasons = <String>[
  'Outside my speciality — please consult the appropriate specialist.',
  'Clinic is full today — please book another day.',
  'Booking details are incomplete or wrong.',
  'Doctor unavailable today.',
];

const List<String> _priorityReasons = <String>[
  'Chest pain / suspected cardiac event',
  'Severe respiratory distress',
  'Active bleeding or major trauma',
  'High-grade fever in a young child',
  'Severe pain needing urgent care',
];

/// Asks for a reason (pick one or type). Returns null if cancelled.
Future<String?> _askReason(
  BuildContext context, {
  required String title,
  required String note,
  required List<String> reasons,
  required String confirm,
  required Color color,
  String? prefill,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _ReasonDialog(
      title: title,
      note: note,
      reasons: reasons,
      confirm: confirm,
      color: color,
      prefill: prefill,
    ),
  );
}

class _ReasonDialog extends StatefulWidget {
  final String title;
  final String note;
  final List<String> reasons;
  final String confirm;
  final Color color;
  final String? prefill;

  const _ReasonDialog({
    required this.title,
    required this.note,
    required this.reasons,
    required this.confirm,
    required this.color,
    this.prefill,
  });

  @override
  State<_ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<_ReasonDialog> {
  String? _picked;
  final TextEditingController _other = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.prefill != null && widget.prefill!.isNotEmpty) {
      _picked = 'Other';
      _other.text = widget.prefill!;
    }
  }

  @override
  void dispose() {
    _other.dispose();
    super.dispose();
  }

  String get _reason =>
      _picked == 'Other' ? _other.text.trim() : (_picked ?? '');

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.note, style: t.bodySmall?.copyWith(color: AppColors.inkMuted)),
            const SizedBox(height: 8),
            for (final String r in <String>[...widget.reasons, 'Other'])
              RadioListTile<String>(
                value: r,
                groupValue: _picked,
                title: Text(r == 'Other' ? 'Other (type the reason)' : r, style: t.bodySmall),
                contentPadding: EdgeInsets.zero,
                dense: true,
                activeColor: widget.color,
                onChanged: (String? v) => setState(() => _picked = v),
              ),
            if (_picked == 'Other')
              TextField(
                controller: _other,
                maxLines: 2,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  hintText: 'Reason…',
                  border: OutlineInputBorder(),
                  contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel', style: TextStyle(color: AppColors.inkMuted)),
        ),
        FilledButton(
          onPressed: _reason.isEmpty ? null : () => Navigator.pop(context, _reason),
          style: FilledButton.styleFrom(
            backgroundColor: widget.color,
            foregroundColor: Colors.white,
            shape: const StadiumBorder(),
          ),
          child: Text(widget.confirm),
        ),
      ],
    );
  }
}

String _clock(DateTime? d) {
  if (d == null) return '';
  final int h12 = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '$h12:${d.minute.toString().padLeft(2, '0')} ${d.hour >= 12 ? 'PM' : 'AM'}';
}

/// Red banner: the patient reported warning signs.
class _UrgentBanner extends StatelessWidget {
  final Appointment appointment;
  final bool busy;
  final VoidCallback onPrioritize;
  final VoidCallback onNotUrgent;

  const _UrgentBanner({
    required this.appointment,
    required this.busy,
    required this.onPrioritize,
    required this.onNotUrgent,
  });

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.danger.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.danger.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.warning_amber_rounded, color: AppColors.danger, size: 20),
              const SizedBox(width: 8),
              Text(
                'Patient reports red-flag symptoms',
                style: t.labelLarge?.copyWith(
                  color: AppColors.danger,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(appointment.urgentSigns.join(' · '),
              style: t.bodySmall?.copyWith(color: AppColors.ink)),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: busy ? null : onNotUrgent,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.ink,
                    side: const BorderSide(color: AppColors.line),
                    backgroundColor: AppColors.white,
                    shape: const StadiumBorder(),
                  ),
                  child: const Text('Non-urgent'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  onPressed: busy ? null : onPrioritize,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.danger,
                    foregroundColor: Colors.white,
                    shape: const StadiumBorder(),
                  ),
                  child: const Text('Triage as emergency'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Shared actions for a request or queue card.
mixin _CardActions<T extends StatefulWidget> on State<T> {
  bool busy = false;

  Future<void> run(Future<void> Function() action, {String? done}) async {
    setState(() => busy = true);
    try {
      await action();
      if (done != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(done)));
      }
    } catch (e) {
      debugPrint('MEDICONNECT ERROR (doctor queue): $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AuthService.friendlyError(e))),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> prioritizeFlow(Appointment a) async {
    final String? reason = await _askReason(
      context,
      title: 'Emergency priority for ${a.patientName}?',
      note: 'This patient goes to the front of the queue. The reason is recorded, '
          'and waiting patients see that an urgent case was seen first (no names).',
      reasons: _priorityReasons,
      confirm: 'Triage as emergency',
      color: AppColors.danger,
      prefill: a.urgentSigns.isEmpty ? null : a.urgentSigns.join(', '),
    );
    if (reason == null) return;
    await run(() => AppointmentRepository.instance.prioritize(a, reason),
        done: '${a.patientName} moved to the front of the queue.');
  }

  Future<void> notUrgentFlow(Appointment a) => run(
        () => AppointmentRepository.instance.markNotUrgent(a),
        done: 'Marked non-urgent. ${a.patientName} keeps their place.',
      );
}

// ─────────────────────────────────────────────────────────────────────────────
// Pending request card
// ─────────────────────────────────────────────────────────────────────────────

class _RequestCard extends StatefulWidget {
  final Appointment appointment;
  final List<Appointment> pendingInOrder;
  final List<Appointment> reserved;

  const _RequestCard({
    required this.appointment,
    required this.pendingInOrder,
    this.reserved = const <Appointment>[],
  });

  @override
  State<_RequestCard> createState() => _RequestCardState();
}

class _RequestCardState extends State<_RequestCard> with _CardActions<_RequestCard> {
  Future<void> _decline() async {
    final Appointment a = widget.appointment;
    final String? reason = await _askReason(
      context,
      title: 'Decline ${a.patientName}?',
      note: 'The patient sees this reason. Every decline is recorded in the fairness report.',
      reasons: _declineReasons,
      confirm: 'Decline',
      color: AppColors.danger,
    );
    if (reason == null) return;
    await run(() => AppointmentRepository.instance.decline(a, reason));
  }

  @override
  Widget build(BuildContext context) {
    final Appointment a = widget.appointment;
    final TextTheme t = Theme.of(context).textTheme;
    final VisitPalette pal = VisitPalette.of(a.isVideo);
    final List<Appointment> order = widget.pendingInOrder;
    final bool isNext = order.isNotEmpty && order.first.id == a.id;
    final Appointment? first = order.isEmpty ? null : order.first;

    return AppCard(
      color: pal.surface,
      borderColor: a.urgentPending ? AppColors.danger : pal.line,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (a.urgentPending)
            _UrgentBanner(
              appointment: a,
              busy: busy,
              onPrioritize: () => prioritizeFlow(a),
              onNotUrgent: () => notUrgentFlow(a),
            ),
          Row(
            children: [
              Expanded(
                child: Text(
                  a.patientName,
                  style: t.titleMedium?.copyWith(
                    color: AppColors.ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: pal.line),
                ),
                child: Text(
                  'Request #${a.bookingNo ?? '-'} · ${_clock(a.createdAt)}',
                  style: t.labelSmall?.copyWith(
                    color: pal.accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            '${a.contact} · ${a.city}',
            style: t.bodySmall?.copyWith(color: AppColors.inkMuted),
          ),
          const SizedBox(height: 8),
          VisitBadge(video: a.isVideo),
          const SizedBox(height: 8),
          Text(a.issue, style: t.bodyMedium?.copyWith(color: AppColors.ink)),
          if (a.previousVisit) ...[
            const SizedBox(height: 6),
            Text(
              a.previousDoctor.isEmpty
                  ? 'Prior consultation'
                  : 'Prior consultation: ${a.previousDoctor}',
              style: t.bodySmall?.copyWith(color: AppColors.inkMuted),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: busy ? null : _decline,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.ink,
                    side: BorderSide(color: pal.line),
                    backgroundColor: AppColors.white,
                    shape: const StadiumBorder(),
                    minimumSize: const Size.fromHeight(46),
                  ),
                  child: const Text('Decline'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: isNext
                    ? FilledButton(
                        onPressed: busy
                            ? null
                            : () => run(() => AppointmentRepository.instance
                                .accept(a,
                                    pendingInOrder: order,
                                    reservedRechecks: widget.reserved)),
                        style: FilledButton.styleFrom(
                          backgroundColor: pal.accent,
                          foregroundColor: AppColors.onRed,
                          disabledBackgroundColor: pal.accentDisabled,
                          disabledForegroundColor: AppColors.onRed,
                          shape: const StadiumBorder(),
                          minimumSize: const Size.fromHeight(46),
                          textStyle: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        child: busy
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.onRed,
                                ),
                              )
                            : const Text('Accept'),
                      )
                    : Container(
                        height: 46,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.white,
                          borderRadius: BorderRadius.circular(23),
                          border: Border.all(color: pal.line),
                        ),
                        child: Text(
                          'Waits for #${first?.bookingNo ?? '-'}',
                          style: t.labelLarge?.copyWith(color: AppColors.inkMuted),
                        ),
                      ),
              ),
            ],
          ),
          if (!a.urgentPending)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: busy ? null : () => prioritizeFlow(a),
                icon: const Icon(Icons.emergency_outlined, size: 18),
                label: const Text('Emergency priority'),
                style: TextButton.styleFrom(foregroundColor: AppColors.danger),
              ),
            ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Queue card (accepted, waiting)
// ─────────────────────────────────────────────────────────────────────────────

class _QueueCard extends StatefulWidget {
  final Appointment appointment;

  const _QueueCard({required this.appointment});

  @override
  State<_QueueCard> createState() => _QueueCardState();
}

class _QueueCardState extends State<_QueueCard> with _CardActions<_QueueCard> {
  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    final Appointment a = widget.appointment;
    final VisitPalette pal = VisitPalette.of(a.isVideo);
    final Color ring = a.priority ? AppColors.danger : pal.accent;

    return AppCard(
      color: pal.surface,
      borderColor: a.priority || a.urgentPending ? AppColors.danger : pal.line,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (a.urgentPending)
            _UrgentBanner(
              appointment: a,
              busy: busy,
              onPrioritize: () => prioritizeFlow(a),
              onNotUrgent: () => notUrgentFlow(a),
            ),
          Row(
            children: [
              Container(
                width: 56,
                height: 56,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.white,
                  border: Border.all(color: ring, width: 1.5),
                ),
                child: Text(
                  '#${a.token ?? '-'}',
                  style: t.titleMedium?.copyWith(
                    color: ring,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (a.priority)
                      Text(
                        'EMERGENCY PRIORITY',
                        style: t.labelSmall?.copyWith(
                          color: AppColors.danger,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1,
                        ),
                      ),
                    Text(
                      a.patientName,
                      style: t.titleMedium?.copyWith(
                        color: AppColors.ink,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      a.issue,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.bodySmall?.copyWith(color: AppColors.inkMuted),
                    ),
                    if (a.priority && (a.priorityReason ?? '').isNotEmpty)
                      Text(
                        'Reason: ${a.priorityReason}',
                        style: t.bodySmall?.copyWith(color: AppColors.danger),
                      )
                    else
                      Text(
                        'Request #${a.bookingNo ?? '-'} · ${a.contact}',
                        style: t.bodySmall?.copyWith(color: AppColors.inkMuted),
                      ),
                    const SizedBox(height: 6),
                    VisitBadge(video: a.isVideo),
                  ],
                ),
              ),
              if (!a.priority && !a.urgentPending)
                IconButton(
                  tooltip: 'Emergency priority',
                  onPressed: busy ? null : () => prioritizeFlow(a),
                  icon: const Icon(Icons.emergency_outlined, color: AppColors.danger),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Helpers
// ─────────────────────────────────────────────────────────────────────────────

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
              color: AppColors.red,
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
    return Text(text, style: const TextStyle(color: AppColors.inkMuted));
  }
}

class _InfoBanner extends StatelessWidget {
  final String text;

  const _InfoBanner(this.text);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.creamDeep,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline_rounded,
              size: 16, color: AppColors.inkMuted),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: AppColors.inkMuted),
            ),
          ),
        ],
      ),
    );
  }
}

class _AcceptAllButton extends StatefulWidget {
  final List<Appointment> pending;
  final List<Appointment> reserved;

  const _AcceptAllButton({required this.pending, this.reserved = const <Appointment>[]});

  @override
  State<_AcceptAllButton> createState() => _AcceptAllButtonState();
}

class _AcceptAllButtonState extends State<_AcceptAllButton> {
  bool _busy = false;

  Future<void> _go() async {
    setState(() => _busy = true);
    try {
      final int n =
          await AppointmentRepository.instance.acceptAllInOrder(
        widget.pending,
        reservedRechecks: widget.reserved,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Accepted $n requests in arrival order.')),
        );
      }
    } catch (e) {
      debugPrint('MEDICONNECT ERROR (accept all): $e');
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
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: _busy ? null : _go,
          icon: const Icon(Icons.done_all_rounded),
          label: Text(_busy
              ? 'Accepting…'
              : 'Accept all ${widget.pending.length} in order'),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.red,
            side: const BorderSide(color: AppColors.red),
            backgroundColor: AppColors.white,
            shape: const StadiumBorder(),
            minimumSize: const Size.fromHeight(48),
          ),
        ),
      ),
    );
  }
}

/// A confirmed re-checkup holding a time slot, waiting for its token.
class _ReservedCard extends StatelessWidget {
  final Appointment appointment;

  const _ReservedCard({required this.appointment});

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    final Appointment a = appointment;
    final VisitPalette pal = VisitPalette.of(a.isVideo);
    final String time = prettyTime(a.recheckTime ?? '');
    return AppCard(
      color: pal.surface,
      borderColor: pal.line,
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.white,
              border: Border.all(color: pal.accent, width: 1.5),
            ),
            child: Icon(Icons.event_available_rounded, color: pal.accent),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'FOLLOW-UP · SLOT $time',
                  style: t.labelSmall?.copyWith(
                    color: pal.accent,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
                Text(
                  a.patientName,
                  style: t.titleMedium?.copyWith(
                    color: AppColors.ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  'Token is given at $time, after patients who booked before then.',
                  style: t.bodySmall?.copyWith(color: AppColors.inkMuted),
                ),
                const SizedBox(height: 6),
                VisitBadge(video: a.isVideo),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
