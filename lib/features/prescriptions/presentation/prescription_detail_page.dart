import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_utils.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_background.dart';
import '../../../shared/widgets/info_row.dart';
import '../../auth/data/auth_service.dart';
import '../../explainer/prescription_explainer_page.dart';
import '../data/prescription.dart';
import '../pdf/prescription_pdf.dart';
import '../../../shared/widgets/responsive.dart';

/// The prescription as the patient sees it (their receipt).
class PrescriptionDetailPage extends StatelessWidget {
  final Prescription prescription;

  const PrescriptionDetailPage({super.key, required this.prescription});

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    final Prescription p = prescription;

    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 40),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IconButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(
                    Icons.arrow_back_rounded,
                    color: AppColors.ink,
                  ),
                ),
                Text(
                  'MEDICONNECT',
                  style: t.labelSmall?.copyWith(
                    color: AppColors.red,
                    letterSpacing: 2,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Prescription',
                  style: t.displaySmall?.copyWith(
                    color: AppColors.ink,
                    fontWeight: FontWeight.w300,
                  ),
                ),
                const SizedBox(height: 20),
                AppCard(
                  child: Column(
                    children: [
                      InfoRow(
                        icon: Icons.medical_services_outlined,
                        label: 'Doctor',
                        value: '${p.doctorName} · ${p.doctorSpeciality}',
                      ),
                      InfoRow(
                        icon: Icons.person_outline_rounded,
                        label: 'Patient',
                        value: p.patientName,
                      ),
                      InfoRow(
                        icon: Icons.event_rounded,
                        label: 'Date',
                        value: prettyDate(p.date),
                      ),
                      InfoRow(
                        icon: Icons.fact_check_outlined,
                        label: 'Diagnosis',
                        value: p.diagnosis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Rx',
                  style: t.headlineMedium?.copyWith(
                    color: AppColors.red,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                ...p.items.asMap().entries.map(
                      (MapEntry<int, PrescriptionItem> e) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: AppCard(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${e.key + 1}.',
                                style: t.titleMedium?.copyWith(
                                  color: AppColors.red,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      e.value.displayName,
                                      style: t.titleSmall?.copyWith(
                                        color: AppColors.ink,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      e.value.directions,
                                      style: t.bodyMedium?.copyWith(
                                        color: AppColors.inkMuted,
                                      ),
                                    ),
                                    if (e.value.notes.isNotEmpty)
                                      Text(
                                        e.value.notes,
                                        style: t.bodySmall?.copyWith(
                                          color: AppColors.inkMuted,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                if (p.advice.isNotEmpty || p.followUpDate.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  AppCard(
                    child: Column(
                      children: [
                        InfoRow(
                          icon: Icons.lightbulb_outline_rounded,
                          label: 'Advice',
                          value: p.advice,
                        ),
                        InfoRow(
                          icon: Icons.event_repeat_rounded,
                          label: 'Follow-up',
                          value: p.followUpDate.isEmpty
                              ? ''
                              : '${prettyDate(p.followUpDate)}, ${prettyTime(p.followUpTime)}',
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      AppRoute<void>(
                        builder: (_) =>
                            PrescriptionExplainerPage(prescription: p),
                      ),
                    ),
                    icon: const Icon(Icons.translate_rounded),
                    label: const Text('Explain in simple words · हिंदी · ગુજરાતી'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.red,
                      side: const BorderSide(color: AppColors.red),
                      backgroundColor: AppColors.white,
                      shape: const StadiumBorder(),
                      minimumSize: const Size.fromHeight(52),
                      textStyle: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                _PdfActions(prescription: p),
                const SizedBox(height: 16),
                Text(
                  'Take medicines only as prescribed. Contact your doctor if you feel worse.',
                  style: t.bodySmall?.copyWith(color: AppColors.inkMuted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "Share PDF" and "Print / Save" buttons for the receipt.
class _PdfActions extends StatefulWidget {
  final Prescription prescription;

  const _PdfActions({required this.prescription});

  @override
  State<_PdfActions> createState() => _PdfActionsState();
}

class _PdfActionsState extends State<_PdfActions> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } catch (e) {
      debugPrint('MEDICONNECT ERROR (pdf): $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Could not create the PDF. Check your internet and try again.'),
        ));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendToPatient() async {
    setState(() => _busy = true);
    try {
      final SendResult r =
          await PrescriptionPdf.sendToPatient(widget.prescription);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(r.openedWhatsApp
            ? 'Tap Send in WhatsApp to deliver the PDF.'
            : r.note),
      ));
    } catch (e) {
      debugPrint('MEDICONNECT ERROR (pdf send): $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Could not create the PDF. Check your internet and try again.'),
        ));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final Prescription p = widget.prescription;
    final bool isDoctor =
        AuthService.instance.currentUser?.uid == p.doctorUid;

    // Doctor: one action — send the PDF to the patient's WhatsApp.
    if (isDoctor) {
      return SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: _busy ? null : _sendToPatient,
          icon: _busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.onRed,
                  ),
                )
              : const Icon(Icons.send_rounded),
          label: Text(_busy
              ? 'Preparing PDF…'
              : 'Send PDF to ${p.patientName} on WhatsApp'),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.red,
            foregroundColor: AppColors.onRed,
            disabledBackgroundColor: AppColors.redDisabled,
            disabledForegroundColor: AppColors.onRed,
            shape: const StadiumBorder(),
            minimumSize: const Size.fromHeight(52),
            textStyle: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      );
    }

    // Patient: share anywhere, or print / save to phone.
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: _busy ? null : () => _run(() => PrescriptionPdf.share(p)),
            icon: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.onRed,
                    ),
                  )
                : const Icon(Icons.picture_as_pdf_rounded),
            label: Text(_busy ? 'Preparing PDF…' : 'Share prescription PDF'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.red,
              foregroundColor: AppColors.onRed,
              disabledBackgroundColor: AppColors.redDisabled,
              disabledForegroundColor: AppColors.onRed,
              shape: const StadiumBorder(),
              minimumSize: const Size.fromHeight(52),
              textStyle: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed:
                _busy ? null : () => _run(() => PrescriptionPdf.printOrSave(p)),
            icon: const Icon(Icons.print_outlined),
            label: const Text('Print or save to phone'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.ink,
              side: const BorderSide(color: AppColors.line),
              backgroundColor: AppColors.white,
              shape: const StadiumBorder(),
              minimumSize: const Size.fromHeight(50),
            ),
          ),
        ),
      ],
    );
  }
}
