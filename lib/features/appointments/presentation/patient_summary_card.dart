import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_utils.dart';
import '../../prescriptions/data/prescription.dart';
import '../../prescriptions/data/prescription_repository.dart';
import '../data/appointment.dart';

/// Shown on the doctor's Now Serving card: who this patient is and what
/// happened at their earlier visits with this doctor, without opening anything.
class PatientSummaryCard extends StatefulWidget {
  final Appointment appointment;
  final Color accent;

  const PatientSummaryCard({super.key, required this.appointment, this.accent = AppColors.red});

  @override
  State<PatientSummaryCard> createState() => _PatientSummaryCardState();
}

class _PatientSummaryCardState extends State<PatientSummaryCard> {
  late Future<List<Prescription>> _history = _load();

  Future<List<Prescription>> _load() => PrescriptionRepository.instance.history(
        doctorUid: widget.appointment.doctorUid,
        patientUid: widget.appointment.patientUid,
        exceptAppointmentId: widget.appointment.id,
      );

  @override
  void didUpdateWidget(PatientSummaryCard old) {
    super.didUpdateWidget(old);
    if (old.appointment.id != widget.appointment.id) _history = _load();
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    final Appointment a = widget.appointment;
    final List<String> facts = <String>[
      if (a.patientAge != null) '${a.patientAge} y',
      if (a.patientSex.isNotEmpty) a.patientSex,
      if (a.patientWeightKg != null) '${a.patientWeightKg!.toStringAsFixed(a.patientWeightKg! % 1 == 0 ? 0 : 1)} kg',
    ];

    Widget row(IconData icon, String label, String value, {Color? color}) => Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 17, color: color ?? AppColors.inkMuted),
              const SizedBox(width: 8),
              Expanded(
                child: Text.rich(TextSpan(children: <InlineSpan>[
                  TextSpan(text: '$label  ', style: const TextStyle(color: AppColors.inkMuted)),
                  TextSpan(text: value, style: TextStyle(color: color ?? AppColors.ink, fontWeight: FontWeight.w500)),
                ])),
              ),
            ],
          ),
        );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('PATIENT SUMMARY · ${a.patientName.toUpperCase()}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: t.labelSmall?.copyWith(color: widget.accent, letterSpacing: 1.4, fontWeight: FontWeight.w700)),
          if (facts.isNotEmpty) row(Icons.person_outline_rounded, 'Demographics', facts.join(' · ')),
          if (a.issue.isNotEmpty) row(Icons.chat_bubble_outline_rounded, 'Chief complaint', a.issue),
          if (a.urgentSigns.isNotEmpty)
            row(Icons.warning_amber_rounded, 'Red flags', a.urgentSigns.join(', '), color: AppColors.danger),
          FutureBuilder<List<Prescription>>(
            future: _history,
            builder: (BuildContext context, AsyncSnapshot<List<Prescription>> snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: LinearProgressIndicator(minHeight: 2, color: AppColors.red, backgroundColor: AppColors.line),
                );
              }
              final List<Prescription> h = snap.data ?? const <Prescription>[];
              if (snap.hasError || h.isEmpty) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    row(Icons.history_rounded, 'Visit history', snap.hasError ? 'could not load' : 'new patient: first consultation with you'),
                    if (a.previousVisit)
                      row(Icons.medical_services_outlined, 'Prior care',
                          a.previousDoctor.isEmpty ? 'consulted a doctor for this complaint' : 'consulted ${a.previousDoctor} for this complaint'),
                  ],
                );
              }
              final Prescription last = h.first;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  row(Icons.history_rounded, 'Visit history',
                      '${h.length} prior consultation${h.length == 1 ? '' : 's'} with you · last ${prettyDate(last.date)}'),
                  if (last.diagnosis.isNotEmpty)
                    row(Icons.assignment_outlined, 'Last diagnosis', last.diagnosis.split('\n').first),
                  row(Icons.medication_outlined, 'Last Rx',
                      last.items.map((PrescriptionItem i) => '${i.displayName} (${i.frequency})').join(', ')),
                  if (last.followUpDate.isNotEmpty)
                    row(Icons.event_repeat_rounded, 'Follow-up was due', prettyDate(last.followUpDate)),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
