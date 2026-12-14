import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import '../../auth/data/auth_service.dart';
import 'voice_medicine_sheet.dart';
import 'voice_rx_parser.dart';
import 'voice_stats.dart';

/// Measures voice-to-prescription with the doctor's OWN voice, phone and
/// clinic noise: read 20 lines aloud, the app scores every field.
class VoiceRxTestPage extends StatefulWidget {
  const VoiceRxTestPage({super.key});

  @override
  State<VoiceRxTestPage> createState() => _VoiceRxTestPageState();
}

class _Sample {
  final String say;
  final String name;
  final String strength;
  final String? frequency;
  final int? days;
  final String? timing;

  const _Sample(this.say, this.name, this.strength, this.frequency, this.days, this.timing);
}

const List<_Sample> _samples = <_Sample>[
  _Sample('Paracetamol 650, one zero one, five days, after food', 'Paracetamol', '650 mg', '1-0-1', 5, 'After food'),
  _Sample('Azithromycin 500, once a day, three days', 'Azithromycin', '500 mg', '1-0-0', 3, null),
  _Sample('Pantoprazole 40, once daily before breakfast, fourteen days', 'Pantoprazole', '40 mg', '1-0-0', 14, 'Before food'),
  _Sample('Amoxicillin 500, three times a day, five days, after food', 'Amoxicillin', '500 mg', '1-1-1', 5, 'After food'),
  _Sample('Cetirizine 10 mg at night for five days', 'Cetirizine', '10 mg', '0-0-1', 5, null),
  _Sample('Augmentin 625, twice a day, seven days, after food', 'Amoxicillin + Clavulanic acid', '625 mg', '1-0-1', 7, 'After food'),
  _Sample('Metformin 500, twice daily after meals, continue', 'Metformin', '500 mg', '1-0-1', 0, 'After food'),
  _Sample('Montelukast 10 at bedtime for fourteen days', 'Montelukast', '10 mg', '0-0-1', 14, 'Bedtime'),
  _Sample('Cefixime 200, twice a day for seven days', 'Cefixime', '200 mg', '1-0-1', 7, null),
  _Sample('Ondansetron 4 mg when needed for vomiting', 'Ondansetron', '4 mg', 'SOS', null, null),
  _Sample('Telmisartan 40, once a day, continue', 'Telmisartan', '40 mg', '1-0-0', 0, null),
  _Sample('Vitamin D3 sixty thousand, once a week, for eight weeks', 'Vitamin D3 (Cholecalciferol)', '60000 IU', '1-0-0', 56, null),
  _Sample('Levocetirizine 5 mg, zero zero one, ten days', 'Levocetirizine', '5 mg', '0-0-1', 10, null),
  _Sample('Ibuprofen 400, twice a day after food, three days', 'Ibuprofen', '400 mg', '1-0-1', 3, 'After food'),
  _Sample('Atorvastatin 10 at night for three months', 'Atorvastatin', '10 mg', '0-0-1', 90, null),
  _Sample('Domperidone 10, three times a day before food, five days', 'Domperidone', '10 mg', '1-1-1', 5, 'Before food'),
  _Sample('Prednisolone 10 mg once a day after breakfast for five days', 'Prednisolone', '10 mg', '1-0-0', 5, 'After food'),
  _Sample('Glimepiride 1 mg once daily before breakfast, continue', 'Glimepiride', '1 mg', '1-0-0', 0, 'Before food'),
  _Sample('Clotrimazole cream twice a day for two weeks', 'Clotrimazole', '', '1-0-1', 14, null),
  _Sample('Dolo 650 SOS for fever', 'Paracetamol', '650 mg', 'SOS', null, null),
];

class _Outcome {
  final VoiceRxResult r;
  final List<String> wrong; // field names that did not match

  const _Outcome(this.r, this.wrong);
}

class _VoiceRxTestPageState extends State<VoiceRxTestPage> {
  int _i = 0;
  final Map<int, _Outcome> _results = <int, _Outcome>{};

  static String _daysLabel(int? d) => d == null ? '—' : (d == 0 ? 'ongoing' : '$d days');

  List<String> _compare(_Sample s, VoiceRxResult r) {
    final List<String> wrong = <String>[];
    if (r.medicine?.name != s.name) wrong.add('drug');
    if (r.strength != s.strength) wrong.add('strength');
    if (r.frequency != s.frequency) wrong.add('frequency');
    if (r.days != s.days) wrong.add('duration');
    if (r.timing != s.timing) wrong.add('timing');
    return wrong;
  }

  Future<void> _read() async {
    final _Sample s = _samples[_i];
    final VoiceRxResult? r = await listenForMedicine(context, readThis: s.say);
    if (r == null || !mounted) return;
    setState(() => _results[_i] = _Outcome(r, _compare(s, r)));
  }

  String _report() {
    final int n = _results.length;
    final int full = _results.values.where((_Outcome o) => o.wrong.isEmpty).length;
    final int wrongFields = _results.values.fold(0, (int a, _Outcome o) => a + o.wrong.length);
    final StringBuffer b = StringBuffer()
      ..writeln('MediConnect dictation calibration: $full/$n lines fully right '
          '(${n == 0 ? 0 : (full * 100 / n).round()}%), '
          'fields right ${n == 0 ? 0 : (((n * 5) - wrongFields) * 100 / (n * 5)).toStringAsFixed(1)}%');
    _results.forEach((int i, _Outcome o) {
      if (o.wrong.isNotEmpty) {
        b.writeln('• Said: "${_samples[i].say}"\n  Heard: "${o.r.heard}"\n  Wrong: ${o.wrong.join(', ')}');
      }
    });
    return b.toString();
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    final bool finished = _results.length == _samples.length;
    final int full = _results.values.where((_Outcome o) => o.wrong.isEmpty).length;
    final int n = _results.length;
    final int wrongFields = _results.values.fold(0, (int a, _Outcome o) => a + o.wrong.length);
    final _Outcome? cur = _results[_i];
    final String? uid = AuthService.instance.currentUser?.uid;

    return Scaffold(
      appBar: AppBar(title: const Text('Dictation calibration')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        children: [
          Text(
            'Dictate each Rx line as you would for a patient, in your OPD. The app scores every '
            'field: drug, strength, frequency, duration and timing.',
            style: t.bodyMedium?.copyWith(color: AppColors.inkMuted),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _Stat(label: 'Lines fully right', value: n == 0 ? '—' : '${(full * 100 / n).round()}%', sub: '$full of $n'),
              const SizedBox(width: 12),
              _Stat(
                label: 'Fields right',
                value: n == 0 ? '—' : '${(((n * 5) - wrongFields) * 100 / (n * 5)).toStringAsFixed(1)}%',
                sub: '${n * 5 - wrongFields} of ${n * 5}',
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (!finished || cur != null) ...[
            Text('RX LINE ${_i + 1} OF ${_samples.length}',
                style: t.labelSmall?.copyWith(color: AppColors.red, letterSpacing: 1.6, fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Text('“${_samples[_i].say}”', style: t.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 12),
            if (cur != null) _ResultBox(sample: _samples[_i], outcome: cur, daysLabel: _daysLabel),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _read,
                    icon: const Icon(Icons.mic_rounded),
                    label: Text(cur == null ? 'Dictate' : 'Dictate again'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.red,
                      side: const BorderSide(color: AppColors.red),
                      shape: const StadiumBorder(),
                      minimumSize: const Size.fromHeight(48),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: cur == null || _i == _samples.length - 1 ? null : () => setState(() => _i++),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.red,
                      shape: const StadiumBorder(),
                      minimumSize: const Size.fromHeight(48),
                    ),
                    child: const Text('Next line'),
                  ),
                ),
              ],
            ),
          ],
          if (n > 0) ...[
            const SizedBox(height: 16),
            TextButton.icon(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: _report()));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Results copied. Paste them to share.')),
                );
              },
              icon: const Icon(Icons.copy_rounded),
              label: const Text('Copy results'),
            ),
          ],
          if (uid != null) ...[
            const SizedBox(height: 20),
            StreamBuilder<VoiceStats>(
              stream: VoiceStats.watch(uid),
              builder: (BuildContext context, AsyncSnapshot<VoiceStats> snap) {
                final VoiceStats s = snap.data ?? const VoiceStats();
                return Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.line),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('IN CLINICAL USE',
                          style: t.labelSmall?.copyWith(color: AppColors.red, letterSpacing: 1.6, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      Text(
                        s.lines == 0
                            ? 'No dictated Rx lines yet. Every line you add after dictating is counted here.'
                            : '${(s.lineAccuracy * 100).toStringAsFixed(1)}% of ${s.lines} dictated Rx lines were added '
                                'without changes · ${(s.fieldAccuracy * 100).toStringAsFixed(1)}% of fields right',
                        style: t.bodyMedium,
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  final String sub;

  const _Stat({required this.label, required this.value, required this.sub});

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value, style: t.headlineSmall?.copyWith(color: AppColors.red, fontWeight: FontWeight.w700)),
            Text(label, style: t.bodySmall?.copyWith(color: AppColors.ink)),
            Text(sub, style: t.bodySmall?.copyWith(color: AppColors.inkMuted)),
          ],
        ),
      ),
    );
  }
}

class _ResultBox extends StatelessWidget {
  final _Sample sample;
  final _Outcome outcome;
  final String Function(int?) daysLabel;

  const _ResultBox({required this.sample, required this.outcome, required this.daysLabel});

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    final VoiceRxResult r = outcome.r;
    Widget row(String field, String got, String want) {
      final bool ok = !outcome.wrong.contains(field);
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(ok ? Icons.check_circle_rounded : Icons.cancel_rounded,
                size: 18, color: ok ? AppColors.success : AppColors.danger),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                ok ? '$field: $got' : '$field: $got  (expected $want)',
                style: t.bodyMedium,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: outcome.wrong.isEmpty ? const Color(0x141E9E6A) : const Color(0x14B3261E),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Heard: “${r.heard}”', style: t.bodySmall?.copyWith(color: AppColors.inkMuted)),
          const SizedBox(height: 6),
          row('drug', r.medicine?.name ?? 'not found', sample.name),
          row('strength', r.strength.isEmpty ? '—' : r.strength, sample.strength.isEmpty ? '—' : sample.strength),
          row('frequency', r.frequency ?? '—', sample.frequency ?? '—'),
          row('duration', daysLabel(r.days), daysLabel(sample.days)),
          row('timing', r.timing ?? '—', sample.timing ?? '—'),
        ],
      ),
    );
  }
}
