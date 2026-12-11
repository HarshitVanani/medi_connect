import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_utils.dart';
import '../../../shared/widgets/dictate_button.dart';
import '../data/medical_report.dart';
import 'report_widgets.dart';

/// Full-screen editor for the doctor's review note: a large text box,
/// dictation (English / Hindi / Gujarati) and ready-made phrases.
/// Returns the note text, or null if the doctor goes back.
class ReviewNotePage extends StatefulWidget {
  final MedicalReport report;

  /// Extra quick phrases shown first (e.g. the lab-values summary).
  final List<String> suggested;

  const ReviewNotePage({super.key, required this.report, this.suggested = const <String>[]});

  @override
  State<ReviewNotePage> createState() => _ReviewNotePageState();
}

class _ReviewNotePageState extends State<ReviewNotePage> {
  static const int _maxLength = 800;

  static const List<String> _phrases = <String>[
    'All values are within the normal range.',
    'Slightly outside the normal range, nothing to worry about.',
    'Continue your current medicines.',
    'Repeat this test after 1 month.',
    'Repeat this test after 3 months.',
    'Drink more water and follow the diet advice.',
    'Please book a visit to discuss this report.',
    'Please visit the clinic today.',
  ];

  late final TextEditingController _note =
      TextEditingController(text: widget.report.doctorNote);

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _addPhrase(String p) {
    final String cur = _note.text.trimRight();
    final String next = cur.isEmpty ? p : '$cur\n$p';
    if (next.length > _maxLength) return;
    _note.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
  }

  void _done([String? value]) {
    FocusScope.of(context).unfocus();
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    final MedicalReport r = widget.report;
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: AppBar(
        backgroundColor: AppColors.white,
        surfaceTintColor: AppColors.white,
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.close_rounded),
          onPressed: () => _done(),
        ),
        title: Text(r.isReviewed ? 'Edit note' : 'Review report'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                children: [
                  // What is being reviewed
                  Row(
                    children: [
                      ReportThumb(report: r, width: 48, height: 60),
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
                                color: AppColors.ink,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              '${r.patientName} · ${ReportType.label(r.type)} · '
                              '${prettyDate(r.reportDate)}',
                              maxLines: 2,
                              style: t.bodySmall?.copyWith(color: AppColors.inkMuted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Note for the patient',
                    style: t.titleSmall?.copyWith(
                      color: AppColors.ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Optional. The patient sees it under this report in their Care Plan.',
                    style: t.bodySmall?.copyWith(color: AppColors.inkMuted),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _note,
                    minLines: 8,
                    maxLines: 14,
                    maxLength: _maxLength,
                    keyboardType: TextInputType.multiline,
                    textCapitalization: TextCapitalization.sentences,
                    style: t.bodyLarge?.copyWith(color: AppColors.ink, height: 1.4),
                    decoration: InputDecoration(
                      hintText: 'e.g. Haemoglobin is low. Continue iron tablets '
                          'and repeat CBC after 1 month.',
                      filled: true,
                      fillColor: AppColors.surface,
                      alignLabelWithHint: true,
                      contentPadding: const EdgeInsets.fromLTRB(16, 16, 8, 16),
                      suffixIcon: Align(
                        widthFactor: 1,
                        heightFactor: 1,
                        alignment: Alignment.topCenter,
                        child: DictateButton(controller: _note),
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(18),
                        borderSide: const BorderSide(color: AppColors.line),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(18),
                        borderSide: const BorderSide(color: AppColors.line),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(18),
                        borderSide: const BorderSide(color: AppColors.red, width: 1.5),
                      ),
                    ),
                  ),
                  const DictationLanguageChips(),
                  const SizedBox(height: 14),
                  for (final String p in widget.suggested) ...[
                    Material(
                      color: AppColors.creamDeep,
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => _addPhrase(p),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.auto_awesome_outlined,
                                  size: 18, color: AppColors.red),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Add the lab summary',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.red,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(p, style: t.bodySmall?.copyWith(color: AppColors.ink)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  Text(
                    'Quick phrases',
                    style: t.titleSmall?.copyWith(
                      color: AppColors.ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final String p in _phrases)
                        ActionChip(
                          label: Text(p),
                          avatar: const Icon(Icons.add_rounded, size: 16, color: AppColors.red),
                          backgroundColor: AppColors.surface,
                          side: const BorderSide(color: AppColors.line),
                          labelStyle: const TextStyle(fontSize: 12.5, color: AppColors.ink),
                          onPressed: () => _addPhrase(p),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: FilledButton.icon(
                onPressed: () => _done(_note.text),
                icon: const Icon(Icons.task_alt_rounded),
                label: Text(r.isReviewed ? 'Save note' : 'Mark reviewed'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.red,
                  foregroundColor: AppColors.onRed,
                  shape: const StadiumBorder(),
                  minimumSize: const Size.fromHeight(52),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
