import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/date_utils.dart';
import '../../shared/widgets/app_card.dart';
import '../appointments/data/appointment.dart';
import '../auth/data/auth_service.dart';
import 'transcribe_calibration_page.dart';
import 'transcript_model.dart';
import 'transcript_record_page.dart';
import 'transcript_repository.dart';
import 'transcript_view_page.dart';
import '../../shared/widgets/responsive.dart';

/// Lists the patient's appointments that can be transcribed.
/// Shows accepted/examining (can record) and completed (view saved transcript).
class TranscribePage extends StatelessWidget {
  const TranscribePage({super.key});

  @override
  Widget build(BuildContext context) {
    final user = AuthService.instance.currentUser;
    if (user == null) return const SizedBox.shrink();
    final TextTheme t = Theme.of(context).textTheme;

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 4),
            child: Text(
              'Transcribe',
              style: t.displaySmall?.copyWith(
                color: AppColors.ink,
                fontWeight: FontWeight.w300,
                height: 1.1,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 4),
            child: Text(
              'Record your consultation so you have the doctor\'s words in writing.',
              style: t.bodyMedium?.copyWith(color: AppColors.inkMuted),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 24, 8),
            child: TextButton.icon(
              onPressed: () => Navigator.of(context).push(
                AppRoute<void>(builder: (_) => const TranscribeCalibrationPage()),
              ),
              icon: const Icon(Icons.tune_rounded, size: 18),
              label: const Text('Calibrate transcriber'),
              style: TextButton.styleFrom(foregroundColor: AppColors.red),
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              // No orderBy here — combining whereIn + orderBy requires a
              // composite Firestore index. We sort client-side instead.
              stream: FirebaseFirestore.instance
                  .collection('appointments')
                  .where('patientUid', isEqualTo: user.uid)
                  .where('status', whereIn: [
                    AppointmentStatus.accepted,
                    AppointmentStatus.examining,
                    AppointmentStatus.completed,
                  ])
                  .snapshots(),
              builder: (context, snap) {
                if (snap.hasError) {
                  return _Msg('Could not load appointments: ${snap.error}');
                }
                if (!snap.hasData) {
                  return const Center(
                    child: CircularProgressIndicator(color: AppColors.red),
                  );
                }
                final appts = snap.data!.docs
                    .map((d) => Appointment.fromDoc(d))
                    .toList()
                  // Sort newest-first client-side (avoids composite index)
                  ..sort((a, b) => b.date.compareTo(a.date));
                if (appts.isEmpty) {
                  return const _Msg(
                    'No appointments yet. Once a doctor accepts your booking, you can start recording.',
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(24, 4, 24, 130),
                  itemCount: appts.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, i) =>
                      _ApptTile(appt: appts[i], patientUid: user.uid),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ApptTile extends StatelessWidget {
  final Appointment appt;
  final String patientUid;

  const _ApptTile({required this.appt, required this.patientUid});

  bool get _canRecord =>
      appt.status == AppointmentStatus.accepted ||
      appt.status == AppointmentStatus.examining;

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;

    return StreamBuilder<Transcript?>(
      stream: Stream.fromFuture(
        TranscriptRepository.instance.get(appt.id),
      ),
      builder: (context, snap) {
        final Transcript? saved = snap.data;
        final bool hasTranscript = saved != null;

        return GestureDetector(
          onTap: () {
            if (_canRecord || !hasTranscript) {
              Navigator.of(context).push(AppRoute<void>(
                builder: (_) => TranscriptRecordPage(appointment: appt),
              ));
            } else {
              Navigator.of(context).push(AppRoute<void>(
                builder: (_) => TranscriptViewPage(transcript: saved),
              ));
            }
          },
          child: AppCard(
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: const BoxDecoration(
                    color: AppColors.creamDeep,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    _canRecord
                        ? Icons.mic_rounded
                        : (hasTranscript
                            ? Icons.article_rounded
                            : Icons.mic_off_rounded),
                    color: _canRecord ? AppColors.red : AppColors.navIcon,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        appt.doctorName,
                        style: t.titleSmall?.copyWith(
                            color: AppColors.ink,
                            fontWeight: FontWeight.w600),
                      ),
                      Text(
                        '${appt.doctorSpeciality} · ${prettyDate(appt.date)}',
                        style: t.bodySmall
                            ?.copyWith(color: AppColors.inkMuted),
                      ),
                      const SizedBox(height: 2),
                      _statusChip(),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded,
                    color: AppColors.inkMuted),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _statusChip() {
    String label;
    Color bg;
    Color fg;
    if (_canRecord) {
      label = 'Record consultation';
      bg = AppColors.red.withValues(alpha: 0.1);
      fg = AppColors.red;
    } else {
      label = 'View transcript';
      bg = AppColors.creamDeep;
      fg = AppColors.inkMuted;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(label,
          style: TextStyle(
              fontSize: 11,
              color: fg,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.3)),
    );
  }
}

class _Msg extends StatelessWidget {
  final String text;

  const _Msg(this.text);

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Text(text,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.inkMuted)),
      ),
    );
  }
}
