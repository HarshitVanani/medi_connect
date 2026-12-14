import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_utils.dart';
import '../../appointments/data/appointment.dart';
import '../../explainer/explain_lang.dart';
import '../../xray/xray_result.dart';
import '../../xray/xray_widgets.dart';
import '../data/lab_summary.dart';
import '../data/lab_value.dart';
import '../data/medical_report.dart';
import 'add_report_page.dart';
import 'patient_documents_page.dart';
import 'report_viewer_page.dart';
import '../../../shared/widgets/responsive.dart';

/// Decodes a report's small preview once and keeps it.
final Map<String, Uint8List> _thumbCache = <String, Uint8List>{};

Uint8List? reportThumb(MedicalReport r) {
  if (r.thumbB64.isEmpty) return null;
  return _thumbCache.putIfAbsent(r.id, () => base64Decode(r.thumbB64));
}

Future<void> openReport(
  BuildContext context,
  MedicalReport r, {
  required bool asDoctor,
  List<MedicalReport>? shares,
  bool viewOnly = false,
}) =>
    Navigator.of(context).push(AppRoute<void>(
      builder: (_) => ReportViewerPage(
        report: r,
        asDoctor: asDoctor,
        shares: shares,
        viewOnly: viewOnly,
      ),
    ));

/// Doctor: add a report to the visit. Patient: open Documents (upload a new
/// one or share a saved one with this appointment's doctor).
Future<void> openAddReport(BuildContext context, Appointment a, {required bool byDoctor}) =>
    Navigator.of(context).push(AppRoute<void>(
      builder: (_) => byDoctor
          ? AddReportPage(appointment: a, byDoctor: true)
          : PatientDocumentsPage(shareTo: a),
    ));

/// "Awaiting review" / "Reviewed" pill.
class ReportStatusPill extends StatelessWidget {
  final MedicalReport report;

  const ReportStatusPill({super.key, required this.report});

  @override
  Widget build(BuildContext context) {
    final bool done = report.isReviewed;
    final Color fg = done ? AppColors.success : const Color(0xFFB7791F);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: fg.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        done ? 'REVIEWED' : 'AWAITING REVIEW',
        style: TextStyle(
          color: fg,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

/// Thumbnail box for a report (falls back to the type icon).
class ReportThumb extends StatelessWidget {
  final MedicalReport report;
  final double width;
  final double height;

  const ReportThumb({super.key, required this.report, this.width = 56, this.height = 70});

  @override
  Widget build(BuildContext context) {
    final Uint8List? bytes = reportThumb(report);
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: width,
        height: height,
        color: AppColors.creamDeep,
        child: bytes == null || bytes.isEmpty
            ? Icon(ReportType.icon(report.type), color: AppColors.red)
            : Image.memory(bytes, fit: BoxFit.cover, gaplessPlayback: true),
      ),
    );
  }
}

/// A report row for lists (doctor Reports tab, patient report lists).
class ReportTile extends StatelessWidget {
  final MedicalReport report;
  final bool asDoctor;
  final bool showPatient;

  const ReportTile({
    super.key,
    required this.report,
    required this.asDoctor,
    this.showPatient = true,
  });

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    final MedicalReport r = report;
    final String who = asDoctor
        ? (showPatient ? r.patientName : '')
        : r.doctorName;
    final String by = r.uploadedBy == 'doctor' ? 'by doctor' : 'by patient';
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => openReport(context, r, asDoctor: asDoctor),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: asDoctor && !r.isReviewed ? const Color(0x66B7791F) : AppColors.line,
            ),
          ),
          child: Row(
            children: [
              ReportThumb(report: r),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      r.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.titleSmall?.copyWith(
                          color: AppColors.ink, fontWeight: FontWeight.w700),
                    ),
                    Text(
                      [
                        if (who.isNotEmpty) who,
                        ReportType.label(r.type),
                        prettyDate(r.reportDate),
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.bodySmall?.copyWith(color: AppColors.inkMuted),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        ReportStatusPill(report: r),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            '${r.pageCount} ${r.pageCount == 1 ? 'page' : 'pages'} · $by',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11, color: AppColors.inkMuted),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppColors.inkMuted),
            ],
          ),
        ),
      ),
    );
  }
}

/// Reports block inside a Care Plan visit container. View only: the Care
/// Plan shows a visit's documents once the doctor has reviewed them, each
/// with the doctor's note.
class VisitReportsSection extends StatelessWidget {
  final List<MedicalReport> reports; // reviewed only

  const VisitReportsSection({super.key, required this.reports});

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: const BoxDecoration(
                  color: AppColors.creamDeep,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.folder_copy_outlined, color: AppColors.success, size: 19),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'REPORTS',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.success,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                      ),
                    ),
                    Text(
                      '${reports.length} reviewed by the doctor',
                      style: t.bodySmall?.copyWith(color: AppColors.inkMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          for (final MedicalReport r in reports) _ReviewedRow(report: r),
        ],
      ),
    );
  }
}

/// One reviewed report: preview, name, and the doctor's note.
class _ReviewedRow extends StatelessWidget {
  final MedicalReport report;

  const _ReviewedRow({required this.report});

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    final MedicalReport r = report;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => openReport(context, r, asDoctor: false, viewOnly: true),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ReportThumb(report: r, width: 44, height: 56),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    r.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.bodyMedium?.copyWith(
                      color: AppColors.ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    '${ReportType.label(r.type)} · ${prettyDate(r.reportDate)}',
                    style: t.bodySmall?.copyWith(color: AppColors.inkMuted),
                  ),
                  if (r.xrayAi?.outcome != null && r.xrayAi!.isChest)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        XrayOutcome.title(r.xrayAi!.outcome!, ExplainLang.en),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: outcomeColor(r.xrayAi!.outcome!),
                        ),
                      ),
                    ),
                  if (r.hasLabValues)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        LabSummary.counts(r.labValues),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: r.labValues.any((LabValue v) => LabStatus.isAbnormal(v.status))
                              ? AppColors.red
                              : AppColors.success,
                        ),
                      ),
                    ),
                  const SizedBox(height: 4),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      r.doctorNote.isNotEmpty
                          ? r.doctorNote
                          : 'Reviewed by the doctor. No note added.',
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: t.bodySmall?.copyWith(
                        color: AppColors.ink,
                        fontStyle: r.doctorNote.isEmpty ? FontStyle.italic : null,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            const Padding(
              padding: EdgeInsets.only(top: 16),
              child: Icon(Icons.chevron_right_rounded, color: AppColors.inkMuted),
            ),
          ],
        ),
      ),
    );
  }
}
