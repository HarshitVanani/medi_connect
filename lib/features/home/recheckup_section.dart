import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/date_utils.dart';
import '../../core/utils/name_utils.dart';
import '../appointments/data/appointment.dart';
import '../appointments/data/appointment_repository.dart';
import '../auth/data/auth_service.dart';
import '../recheck/recheck_service.dart';
import '../recheck/recheck_watcher.dart';
import '../prescriptions/data/prescription.dart';
import '../prescriptions/data/prescription_repository.dart';

/// Countdown to the next re-checkup the doctor set. Hidden when there is none.
/// Also runs the re-checkup auto-booking (1 day before).
class RecheckupSection extends StatefulWidget {
  const RecheckupSection({super.key});

  @override
  State<RecheckupSection> createState() => _RecheckupSectionState();
}

class _RecheckupSectionState extends State<RecheckupSection> {
  Timer? _timer;
  // Created once: the 1-minute timer rebuilds this widget, and new streams
  // on every rebuild would make the card flicker.
  Stream<List<Prescription>>? _presc;
  Stream<List<Appointment>>? _appts;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthService.instance.currentUser;
    if (user == null) return const SizedBox.shrink();
    final TextTheme t = Theme.of(context).textTheme;

    _presc ??= PrescriptionRepository.instance.watchForPatient(user.uid);
    _appts ??= AppointmentRepository.instance.watchForPatient(user.uid);

    return StreamBuilder<List<Appointment>>(
      stream: _appts,
      builder: (BuildContext context, AsyncSnapshot<List<Appointment>> apptSnap) {
        final List<Appointment> appts = apptSnap.data ?? <Appointment>[];
        return StreamBuilder<List<Prescription>>(
      stream: _presc,
      builder: (BuildContext context, AsyncSnapshot<List<Prescription>> snap) {
        final List<Prescription> all = snap.data ?? <Prescription>[];
        final DateTime now = DateTime.now();

        Prescription? next;
        DateTime? nextAt;
        for (final Prescription p in all) {
          final DateTime? at = p.followUpAt;
          if (at == null || at.isBefore(now)) continue;
          // Patient cancelled this re-checkup: no countdown on Home.
          if (RecheckService.isCancelled(p, appts)) continue;
          if (nextAt == null || at.isBefore(nextAt)) {
            next = p;
            nextAt = at;
          }
        }
        final Widget watcher = RecheckWatcher(patientUid: user.uid);
        if (next == null || nextAt == null) return watcher;
        final String left = countdownLabel(nextAt, now: now);

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            watcher,
            Padding(
          padding: const EdgeInsets.only(bottom: 24),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.red,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'RE-CHECKUP',
                        style: TextStyle(
                          color: Color(0xCCFFFFFF),
                          fontSize: 11,
                          letterSpacing: 1.6,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        withDr(next.doctorName),
                        style: t.titleMedium?.copyWith(
                          color: AppColors.onRed,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        '${prettyDate(next.followUpDate)}, ${prettyTime(next.followUpTime)}',
                        style: const TextStyle(color: Color(0xE6FFFFFF)),
                      ),
                    ],
                  ),
                ),
                Column(
                  children: [
                    Text(
                      left,
                      style: t.headlineSmall?.copyWith(
                        color: AppColors.onRed,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Text(
                      'left',
                      style: TextStyle(color: Color(0xE6FFFFFF)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
          ],
        );
      },
    );
      },
    );
  }
}
