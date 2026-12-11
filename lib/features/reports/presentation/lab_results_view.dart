import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../explainer/explain_lang.dart';
import '../data/lab_reference.dart';
import '../data/lab_summary.dart';
import '../data/lab_value.dart';

const Color _amber = Color(0xFFB7791F);

Color labStatusColor(String s) {
  if (LabStatus.isCritical(s)) return AppColors.danger;
  if (LabStatus.isAbnormal(s)) return LabStatus.isLow(s) ? const Color(0xFF2E7DB8) : AppColors.red;
  if (s == LabStatus.normal) return AppColors.success;
  return AppColors.inkMuted;
}

IconData labStatusIcon(String s) {
  if (LabStatus.isCritical(s)) return Icons.warning_amber_rounded;
  if (LabStatus.isLow(s)) return Icons.arrow_downward_rounded;
  if (LabStatus.isAbnormal(s)) return Icons.arrow_upward_rounded;
  if (s == LabStatus.normal) return Icons.check_rounded;
  return Icons.remove_rounded;
}

/// Lab results as a readable list: summary, then each value with its
/// normal range, a coloured status and what the test means.
class LabResultsView extends StatefulWidget {
  final List<LabValue> values;
  final bool asDoctor;
  final VoidCallback? onEdit; // doctor: edit the values

  const LabResultsView({
    super.key,
    required this.values,
    required this.asDoctor,
    this.onEdit,
  });

  @override
  State<LabResultsView> createState() => _LabResultsViewState();
}

class _LabResultsViewState extends State<LabResultsView> {
  static ExplainLang _last = ExplainLang.en;
  ExplainLang _lang = _last;

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    final List<LabValue> sorted = List<LabValue>.of(widget.values)
      ..sort((LabValue a, LabValue b) => _rank(a.status).compareTo(_rank(b.status)));
    final bool anyCritical = widget.values.any((LabValue v) => LabStatus.isCritical(v.status));
    final bool anyOff = widget.values.any((LabValue v) => LabStatus.isAbnormal(v.status));
    final Color tone = anyCritical
        ? AppColors.danger
        : anyOff
            ? _amber
            : AppColors.success;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
      children: [
        // Language
        Wrap(
          spacing: 8,
          children: [
            for (final ExplainLang l in ExplainLang.values)
              ChoiceChip(
                label: Text(l.label),
                selected: _lang == l,
                showCheckmark: false,
                selectedColor: AppColors.red,
                backgroundColor: AppColors.white,
                side: BorderSide(color: _lang == l ? AppColors.red : AppColors.line),
                labelStyle: TextStyle(
                  color: _lang == l ? AppColors.onRed : AppColors.ink,
                  fontWeight: FontWeight.w600,
                ),
                onSelected: (_) => setState(() => _lang = _last = l),
              ),
          ],
        ),
        const SizedBox(height: 10),

        // Summary
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: tone.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: tone.withValues(alpha: 0.35)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                anyCritical
                    ? Icons.warning_amber_rounded
                    : anyOff
                        ? Icons.info_outline_rounded
                        : Icons.verified_outlined,
                color: tone,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      LabSummary.counts(widget.values),
                      style: TextStyle(color: tone, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      LabSummary.of(widget.values, _lang),
                      style: t.bodyMedium?.copyWith(color: AppColors.ink, height: 1.4),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        for (final LabValue v in sorted) _ValueRow(value: v, lang: _lang),

        const SizedBox(height: 8),
        Text(
          widget.asDoctor
              ? 'The app read these values from the report. Check them against '
                  'the pages before the patient relies on them.'
              : LabSummary.checkedByDoctor.of(_lang),
          style: t.bodySmall?.copyWith(color: AppColors.inkMuted),
        ),
        if (widget.onEdit != null) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: widget.onEdit,
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Edit values'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.red,
              side: const BorderSide(color: AppColors.red),
              shape: const StadiumBorder(),
              minimumSize: const Size.fromHeight(46),
            ),
          ),
        ],
      ],
    );
  }

  static int _rank(String s) {
    if (LabStatus.isCritical(s)) return 0;
    if (LabStatus.isAbnormal(s)) return 1;
    if (s == LabStatus.normal) return 2;
    return 3;
  }
}

class _ValueRow extends StatelessWidget {
  final LabValue value;
  final ExplainLang lang;

  const _ValueRow({required this.value, required this.lang});

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    final LabValue v = value;
    final String s = v.status;
    final Color c = labStatusColor(s);
    final LabTest? test = v.test;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border(left: BorderSide(color: c, width: 4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  v.name,
                  style: t.bodyMedium?.copyWith(
                    color: AppColors.ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${v.valueText} ${v.unit}'.trim(),
                style: t.bodyMedium?.copyWith(color: c, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Text(
                  v.hasRange
                      ? '${LabSummary.normalRange.of(lang)}: ${v.rangeText} ${v.unit}'.trim()
                      : LabSummary.statusWord(LabStatus.unknown, lang),
                  style: t.bodySmall?.copyWith(color: AppColors.inkMuted),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: c.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(labStatusIcon(s), size: 13, color: c),
                    const SizedBox(width: 3),
                    Text(
                      LabSummary.statusWord(s, lang).toUpperCase(),
                      style: TextStyle(
                        color: c,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (!v.rangeFromReport && v.hasRange)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                LabSummary.appRange.of(lang),
                style: const TextStyle(fontSize: 11, color: AppColors.inkMuted, fontStyle: FontStyle.italic),
              ),
            ),
          if (test != null) ...[
            const SizedBox(height: 6),
            Text(
              test.meaning.of(lang),
              style: t.bodySmall?.copyWith(color: AppColors.ink, height: 1.35),
            ),
          ],
        ],
      ),
    );
  }
}
