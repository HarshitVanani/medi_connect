import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/date_utils.dart';
import '../../core/utils/name_utils.dart';
import '../../shared/widgets/app_background.dart';
import '../../shared/widgets/app_card.dart';
import '../prescriptions/data/prescription.dart';
import 'explain_lang.dart';
import 'medicine_explanations.dart';
import 'schedule_text.dart';

/// The prescription explained in simple English, Hindi or Gujarati:
/// a daily schedule, then each medicine — what it is for, how to take it,
/// and safety tips. Works offline. Never changes the doctor's dose.
class PrescriptionExplainerPage extends StatefulWidget {
  final Prescription prescription;

  const PrescriptionExplainerPage({super.key, required this.prescription});

  @override
  State<PrescriptionExplainerPage> createState() =>
      _PrescriptionExplainerPageState();
}

class _PrescriptionExplainerPageState extends State<PrescriptionExplainerPage> {
  // Remembered while the app is open.
  static ExplainLang _lastLang = ExplainLang.en;
  ExplainLang _lang = _lastLang;

  void _setLang(ExplainLang l) {
    _lastLang = l;
    setState(() => _lang = l);
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    final Prescription p = widget.prescription;

    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 40),
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: IconButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.arrow_back_rounded, color: AppColors.ink),
                ),
              ),
              Text(
                ExplainText.title.of(_lang),
                style: t.displaySmall?.copyWith(
                  color: AppColors.ink,
                  fontWeight: FontWeight.w300,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${withDr(p.doctorName)} · ${prettyDate(p.date)}',
                style: t.bodyMedium?.copyWith(color: AppColors.inkMuted),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final ExplainLang l in ExplainLang.values)
                    ChoiceChip(
                      label: Text(l.label),
                      selected: _lang == l,
                      onSelected: (_) => _setLang(l),
                      selectedColor: AppColors.red,
                      backgroundColor: AppColors.white,
                      labelStyle: TextStyle(
                        color: _lang == l ? AppColors.onRed : AppColors.ink,
                        fontWeight: FontWeight.w600,
                      ),
                      side: BorderSide(
                        color: _lang == l ? AppColors.red : AppColors.line,
                      ),
                      showCheckmark: false,
                    ),
                ],
              ),
              const SizedBox(height: 16),
              _Disclaimer(text: ExplainText.disclaimer.of(_lang)),
              const SizedBox(height: 20),
              if (p.diagnosis.trim().isNotEmpty) ...[
                _DoctorWords(
                  label: ExplainText.diagnosis.of(_lang),
                  sub: ExplainText.inDoctorsWords.of(_lang),
                  text: p.diagnosis.trim(),
                ),
                const SizedBox(height: 14),
              ],
              _ScheduleCard(prescription: p, lang: _lang),
              const SizedBox(height: 14),
              for (int i = 0; i < p.items.length; i++) ...[
                _MedicineCard(number: i + 1, item: p.items[i], lang: _lang),
                const SizedBox(height: 12),
              ],
              if (p.advice.trim().isNotEmpty) ...[
                const SizedBox(height: 2),
                _DoctorWords(
                  label: ExplainText.advice.of(_lang),
                  sub: ExplainText.inDoctorsWords.of(_lang),
                  text: p.advice.trim(),
                ),
              ],
              if (p.followUpDate.isNotEmpty) ...[
                const SizedBox(height: 14),
                AppCard(
                  child: Row(
                    children: [
                      const Icon(Icons.event_repeat_rounded, color: AppColors.red),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          '${ExplainText.followUp.of(_lang)}: ${prettyDate(p.followUpDate)}, ${prettyTime(p.followUpTime)}',
                          style: t.titleSmall?.copyWith(
                            color: AppColors.ink,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Disclaimer extends StatelessWidget {
  final String text;

  const _Disclaimer({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.creamDeep,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline_rounded, size: 18, color: AppColors.inkMuted),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: AppColors.ink, height: 1.45),
            ),
          ),
        ],
      ),
    );
  }
}

/// Text the doctor typed, shown as written (not translated).
class _DoctorWords extends StatelessWidget {
  final String label;
  final String sub;
  final String text;

  const _DoctorWords({required this.label, required this.sub, required this.text});

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: t.titleSmall?.copyWith(
              color: AppColors.red,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(sub, style: t.bodySmall?.copyWith(color: AppColors.inkMuted)),
          const SizedBox(height: 6),
          Text(text, style: t.bodyMedium?.copyWith(color: AppColors.ink, height: 1.45)),
        ],
      ),
    );
  }
}

/// Morning / Afternoon / Evening / Night / Only when needed.
class _ScheduleCard extends StatelessWidget {
  final Prescription prescription;
  final ExplainLang lang;

  const _ScheduleCard({required this.prescription, required this.lang});

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    final Map<Slot, List<String>> bySlot = <Slot, List<String>>{};
    final List<String> whenNeeded = <String>[];
    final List<String> other = <String>[];

    for (final PrescriptionItem it in prescription.items) {
      final ParsedDose d = parseFrequency(it.frequency);
      if (d.whenNeeded) {
        whenNeeded.add(it.displayName);
      } else if (!d.understood || d.perSlot.isEmpty) {
        other.add('${it.displayName} (${it.frequency})');
      } else {
        d.perSlot.forEach((Slot s, String v) {
          final bool plural = !(v == '1' || v == '½' || v == '1/2');
          bySlot.putIfAbsent(s, () => <String>[]).add(
              '${it.displayName} — $v ${unitWord(it.form, plural: plural).of(lang)}');
        });
      }
    }

    Widget row(IconData icon, String label, List<String> meds) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: const BoxDecoration(
                color: AppColors.creamDeep,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 18, color: AppColors.red),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: t.titleSmall?.copyWith(
                      color: AppColors.ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  for (final String m in meds)
                    Text(m, style: t.bodyMedium?.copyWith(color: AppColors.ink)),
                ],
              ),
            ),
          ],
        ),
      );
    }

    const Map<Slot, IconData> icons = <Slot, IconData>{
      Slot.morning: Icons.wb_twilight_rounded,
      Slot.afternoon: Icons.wb_sunny_outlined,
      Slot.evening: Icons.nights_stay_outlined,
      Slot.night: Icons.bedtime_outlined,
    };

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            ExplainText.schedule.of(lang),
            style: t.titleMedium?.copyWith(
              color: AppColors.ink,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          for (final Slot s in Slot.values)
            if (bySlot[s] != null) row(icons[s]!, slotName(s).of(lang), bySlot[s]!),
          if (whenNeeded.isNotEmpty)
            row(Icons.healing_outlined, ExplainText.whenNeeded.of(lang), whenNeeded),
          if (other.isNotEmpty)
            row(Icons.notes_rounded, ExplainText.doctorsNote.of(lang), other),
        ],
      ),
    );
  }
}

class _MedicineCard extends StatelessWidget {
  final int number;
  final PrescriptionItem item;
  final ExplainLang lang;

  const _MedicineCard({required this.number, required this.item, required this.lang});

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    final MedicineExplanation? ex = explainMedicine(item.name, item.form);

    Widget section(String label, Widget child) => Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: t.labelLarge?.copyWith(
                  color: AppColors.red,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 3),
              child,
            ],
          ),
        );

    final TextStyle? body = t.bodyMedium?.copyWith(color: AppColors.ink, height: 1.45);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$number.',
                style: t.titleMedium?.copyWith(
                  color: AppColors.red,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  item.displayName,
                  style: t.titleMedium?.copyWith(
                    color: AppColors.ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          section(
            ExplainText.whatFor.of(lang),
            Text(
              ex != null ? ex.use.of(lang) : ExplainText.unknown.of(lang),
              style: ex != null ? body : body?.copyWith(color: AppColors.inkMuted),
            ),
          ),
          section(ExplainText.howTo.of(lang), Text(howToTake(item, lang), style: body)),
          if (ex != null && ex.tips.isNotEmpty)
            section(
              ExplainText.goodToKnow.of(lang),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final Tr tip in ex.tips)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('•  ', style: body),
                          Expanded(child: Text(tip.of(lang), style: body)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          if (item.notes.trim().isNotEmpty)
            section(
              '${ExplainText.doctorsNote.of(lang)} (${ExplainText.inDoctorsWords.of(lang)})',
              Text(item.notes.trim(), style: body),
            ),
        ],
      ),
    );
  }
}
