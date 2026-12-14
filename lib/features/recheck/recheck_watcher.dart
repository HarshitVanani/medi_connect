import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/name_utils.dart';
import '../appointments/data/appointment.dart';
import '../appointments/data/appointment_repository.dart';
import '../prescriptions/data/prescription.dart';
import '../prescriptions/data/prescription_repository.dart';
import '../video/video_call.dart';
import 'recheck_service.dart';

/// Invisible helper on the patient's screens: watches prescriptions and
/// appointments, books due re-checkups (1 day before) and tells the patient.
class RecheckWatcher extends StatefulWidget {
  final String patientUid;

  const RecheckWatcher({super.key, required this.patientUid});

  @override
  State<RecheckWatcher> createState() => _RecheckWatcherState();
}

class _RecheckWatcherState extends State<RecheckWatcher> {
  StreamSubscription<List<Prescription>>? _pSub;
  StreamSubscription<List<Appointment>>? _aSub;
  Timer? _tick;
  List<Prescription>? _presc;
  List<Appointment>? _appts;
  bool _running = false;

  @override
  void initState() {
    super.initState();
    _pSub = PrescriptionRepository.instance
        .watchForPatient(widget.patientUid)
        .listen((List<Prescription> v) {
      _presc = v;
      _check();
    }, onError: (Object e) => debugPrint('MEDICONNECT ERROR (recheck watch): $e'));
    _aSub = AppointmentRepository.instance
        .watchForPatient(widget.patientUid)
        .listen((List<Appointment> v) {
      _appts = v;
      _check();
    }, onError: (Object e) => debugPrint('MEDICONNECT ERROR (recheck watch): $e'));
    // Also re-check every 5 minutes, so the 1-day mark is caught while open.
    _tick = Timer.periodic(const Duration(minutes: 5), (_) => _check());
  }

  @override
  void dispose() {
    _pSub?.cancel();
    _aSub?.cancel();
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _check() async {
    if (_running || _presc == null || _appts == null) return;
    _running = true;
    try {
      final List<AutoBooked> booked = await RecheckService.bookDue(
        prescriptions: _presc!,
        appointments: _appts!,
      );
      for (final AutoBooked b in booked) {
        if (!mounted) return;
        await _showBooked(b);
      }
    } finally {
      _running = false;
    }
  }

  Future<void> _showBooked(AutoBooked b) {
    return showDialog<void>(
      context: context,
      builder: (BuildContext ctx) {
        final TextTheme t = Theme.of(ctx).textTheme;
        return AlertDialog(
          backgroundColor: AppColors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          icon: const Icon(Icons.event_available_rounded, color: AppColors.success, size: 36),
          title: const Text('Re-checkup confirmed'),
          content: Text(
            'Your follow-up visit with ${withDr(b.original.doctorName)} is confirmed for '
            '${b.whenLabel}.\n\nIt was booked automatically with the same details as your '
            'last visit. No approval needed — your token number is given at that time, '
            'after patients who booked before it.',
            style: t.bodyMedium?.copyWith(color: AppColors.ink, height: 1.4),
          ),
          actionsAlignment: MainAxisAlignment.center,
          actionsOverflowDirection: VerticalDirection.down,
          actions: [
            FilledButton.icon(
              onPressed: () async {
                Navigator.of(ctx).pop();
                await VideoCall.openWhatsAppWithText(
                    b.original.contact, b.whatsAppText);
              },
              icon: const Icon(Icons.chat_rounded),
              label: const Text('Save confirmation in WhatsApp'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.red,
                foregroundColor: AppColors.onRed,
                shape: const StadiumBorder(),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('OK', style: TextStyle(color: AppColors.inkMuted)),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
