import 'package:flutter/material.dart';

import '../../../core/data/medicine_catalog.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/medicine_search.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/option_chips.dart';
import '../../../shared/widgets/responsive.dart';
import '../data/prescription.dart';
import '../voice/voice_medicine_sheet.dart';
import '../voice/voice_rx_parser.dart';
import '../voice/voice_rx_test_page.dart';
import '../voice/voice_stats.dart';

const List<String> _frequencies = [
  '1-0-1',
  '1-1-1',
  '1-0-0',
  '0-0-1',
  '0-1-0',
  '1-1-0',
  '0-1-1',
  '1-1-1-1',
  'SOS',
];
const List<int> _durations = [1, 3, 5, 7, 10, 14, 30, 0];
const List<String> _timings = [
  'After food',
  'Before food',
  'With food',
  'Bedtime',
  'Any time',
];

String _durationLabel(int d) {
  if (d <= 0) return 'Ongoing';
  return '$d ${d == 1 ? 'day' : 'days'}';
}

/// Type a medicine name, pick a suggestion, tap strength / frequency /
/// duration / timing chips, then add it to the prescription.
class MedicineComposer extends StatefulWidget {
  final Map<String, int> usage;
  final ValueChanged<PrescriptionItem> onAdd;
  final String? doctorUid; // for the voice accuracy count

  const MedicineComposer({super.key, required this.usage, required this.onAdd, this.doctorUid});

  @override
  State<MedicineComposer> createState() => _MedicineComposerState();
}

class _MedicineComposerState extends State<MedicineComposer> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _strength = TextEditingController();
  final TextEditingController _notes = TextEditingController();
  MedicineEntry? _selected;
  String _frequency = '1-0-1';
  int _duration = 5;
  String _timing = 'After food';
  String? _error;

  // Voice: what was understood, and the form as voice filled it (to count
  // how often the doctor had to change something before adding).
  VoiceRxResult? _voice;
  List<String>? _voiceFilled;

  List<String> get _formNow =>
      <String>[_name.text.trim(), _strength.text.trim(), _frequency, '$_duration', _timing];

  Future<void> _speak() async {
    final VoiceRxResult? r = await listenForMedicine(context, usage: widget.usage);
    if (r == null || !mounted) return;
    setState(() {
      _voice = r;
      _error = null;
      if (r.medicine != null) {
        _selected = r.medicine;
        _name.text = r.medicine!.name;
      } else {
        _selected = null;
        _name.text = _guessName(r.heard);
      }
      _strength.text = r.strength.isNotEmpty
          ? r.strength
          : (r.medicine != null && r.medicine!.strengths.length == 1 ? r.medicine!.strengths.first : '');
      if (r.frequency != null && _frequencies.contains(r.frequency)) _frequency = r.frequency!;
      if (r.days != null) _duration = r.days!;
      if (r.timing != null) _timing = r.timing!;
      if (r.notes.isNotEmpty) _notes.text = r.notes;
      _voiceFilled = _formNow;
    });
  }

  /// Unknown medicine: keep the words before the first number as the name,
  /// so the suggestions list can help.
  static String _guessName(String heard) {
    final List<String> out = <String>[];
    for (final String w in VoiceRxParser.normalize(heard)) {
      if (RegExp(r'^\d').hasMatch(w) ||
          const <String>{'once', 'twice', 'thrice', 'sos', 'bd', 'od', 'tds', 'for', 'at', 'after', 'before', 'when'}
              .contains(w)) {
        break;
      }
      if (const <String>{'tab', 'tablet', 'cap', 'capsule', 'syrup', 'give', 'take'}.contains(w) && out.isEmpty) continue;
      out.add(w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}');
    }
    return out.join(' ');
  }

  @override
  void dispose() {
    _name.dispose();
    _strength.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _pick(MedicineEntry e) {
    setState(() {
      _selected = e;
      _name.text = e.name;
      _strength.text = e.strengths.length == 1 ? e.strengths.first : '';
      _error = null;
    });
    FocusScope.of(context).unfocus();
  }

  void _add() {
    final String name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Enter a medication name first.');
      return;
    }
    final List<String>? filled = _voiceFilled;
    final String? uid = widget.doctorUid;
    if (filled != null && uid != null) {
      final List<String> now = _formNow;
      int changed = 0;
      for (int i = 0; i < filled.length; i++) {
        if (filled[i].toLowerCase() != now[i].toLowerCase()) changed++;
      }
      VoiceStats.record(uid, fields: filled.length, changed: changed);
    }
    widget.onAdd(
      PrescriptionItem(
        name: name,
        form: _selected?.form ?? '',
        strength: _strength.text.trim(),
        frequency: _frequency,
        durationDays: _duration,
        timing: _timing,
        notes: _notes.text.trim(),
      ),
    );
    setState(() {
      _selected = null;
      _name.clear();
      _strength.clear();
      _notes.clear();
      _error = null;
      _voice = null;
      _voiceFilled = null;
    });
  }

  Widget _voiceBanner(VoiceRxResult r) {
    final TextTheme t = Theme.of(context).textTheme;
    Widget line(String label, bool ok, String value, String missing) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(ok ? Icons.check_circle_rounded : Icons.error_outline_rounded,
                  size: 18, color: ok ? AppColors.success : const Color(0xFFB7791F)),
              const SizedBox(width: 8),
              Expanded(
                child: Text.rich(TextSpan(children: <InlineSpan>[
                  TextSpan(text: '$label: ', style: const TextStyle(color: AppColors.inkMuted)),
                  TextSpan(
                    text: ok ? value : missing,
                    style: TextStyle(
                      color: ok ? AppColors.ink : const Color(0xFFB7791F),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ])),
              ),
            ],
          ),
        );
    final String dur = r.days == null ? '' : (r.days == 0 ? 'Ongoing' : '${r.days} days');
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 10),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.red.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('FROM DICTATION · VERIFY, THEN TAP ADD',
                    style: t.labelSmall?.copyWith(color: AppColors.red, letterSpacing: 1.2, fontWeight: FontWeight.w700)),
              ),
              IconButton(
                tooltip: 'Clear',
                visualDensity: VisualDensity.compact,
                onPressed: () => setState(() {
                  _voice = null;
                  _voiceFilled = null;
                }),
                icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.inkMuted),
              ),
            ],
          ),
          Text('Heard: “${r.heard}”', style: t.bodySmall?.copyWith(color: AppColors.inkMuted)),
          const SizedBox(height: 6),
          line('Medicine', r.nameSure, '${r.medicine?.name ?? ''} · ${r.medicine?.form ?? ''}',
              r.medicine == null ? 'not in formulary: type or pick below' : '${r.medicine!.name}? near match, please verify'),
          line('Strength', r.strength.isNotEmpty, r.strength, 'not dictated: verify below'),
          line('Frequency', r.frequency != null, r.frequency ?? '', 'not dictated: kept $_frequency'),
          line('Duration', r.days != null, dur, 'not dictated: kept ${_durationLabel(_duration)}'),
          line('Timing', r.timing != null, r.timing ?? '', 'not dictated: kept $_timing'),
        ],
      ),
    );
  }

  Widget _label(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: AppColors.inkMuted,
              letterSpacing: 1.6,
            ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    final bool showSuggestions =
        _selected == null && _name.text.trim().isNotEmpty;
    final List<MedicineEntry> suggestions = showSuggestions
        ? MedicineSearch.suggest(_name.text, usage: widget.usage)
        : const <MedicineEntry>[];

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'ADD MEDICATION',
            style: t.labelSmall?.copyWith(
              color: AppColors.red,
              letterSpacing: 1.6,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _speak,
                  icon: const Icon(Icons.mic_rounded),
                  label: const Text('Dictate medication'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.red,
                    side: const BorderSide(color: AppColors.red),
                    backgroundColor: AppColors.white,
                    shape: const StadiumBorder(),
                    minimumSize: const Size.fromHeight(46),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              TextButton(
                onPressed: () => Navigator.of(context).push(
                  AppRoute<void>(builder: (_) => const VoiceRxTestPage()),
                ),
                child: const Text('Calibrate dictation'),
              ),
            ],
          ),
          if (_voice != null) _voiceBanner(_voice!),
          const SizedBox(height: 12),
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              hintText: 'Generic or brand, e.g. para, amox, pan...',
              prefixIcon: Icon(Icons.medication_outlined),
            ),
            onChanged: (_) => setState(() {
              _selected = null;
              _error = null;
            }),
          ),
          if (suggestions.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.line),
              ),
              child: Column(
                children: suggestions.map((MedicineEntry e) {
                  final int used = widget.usage[e.name.toLowerCase()] ?? 0;
                  final String sub = e.brands.isNotEmpty
                      ? 'Also: ${e.brands.take(3).join(', ')}'
                      : (e.strengths.isNotEmpty ? e.strengths.join(', ') : '');
                  return ListTile(
                    dense: true,
                    onTap: () => _pick(e),
                    title: Text(
                      '${e.name} · ${e.form}',
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: sub.isEmpty
                        ? null
                        : Text(
                            sub,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: AppColors.inkMuted),
                          ),
                    trailing: used > 0
                        ? const Text(
                            'FREQUENT',
                            style: TextStyle(
                              color: AppColors.red,
                              fontSize: 10,
                              letterSpacing: 1.2,
                              fontWeight: FontWeight.w700,
                            ),
                          )
                        : null,
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Not in the formulary? Keep typing and add it as written.',
              style: t.bodySmall?.copyWith(color: AppColors.inkMuted),
            ),
          ],
          _label('STRENGTH'),
          if (_selected != null && _selected!.strengths.isNotEmpty) ...[
            OptionChips(
              options: _selected!.strengths,
              selected: _strength.text,
              onSelected: (String s) => setState(() => _strength.text = s),
            ),
            const SizedBox(height: 8),
          ],
          TextField(
            controller: _strength,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              hintText: 'Strength (optional), e.g. 500 mg',
            ),
          ),
          _label('FREQUENCY  (morning - afternoon - night · OD / BD / TDS)'),
          OptionChips(
            options: _frequencies,
            selected: _frequency,
            onSelected: (String f) => setState(() => _frequency = f),
          ),
          _label('DURATION'),
          Builder(builder: (BuildContext context) {
            // A spoken duration that is not a preset (e.g. 21 days) is shown too.
            final List<int> opts = <int>[
              ..._durations.where((int d) => d > 0),
              if (_duration > 0 && !_durations.contains(_duration)) _duration,
            ]..sort();
            opts.add(0);
            return OptionChips(
              options: opts.map(_durationLabel).toList(),
              selected: _durationLabel(_duration),
              onSelected: (String label) => setState(() {
                _duration = opts.firstWhere((int d) => _durationLabel(d) == label);
              }),
            );
          }),
          _label('TIMING (RELATION TO FOOD)'),
          OptionChips(
            options: _timings,
            selected: _timing,
            onSelected: (String s) => setState(() => _timing = s),
          ),
          _label('INSTRUCTIONS (OPTIONAL)'),
          TextField(
            controller: _notes,
            decoration: const InputDecoration(
              hintText: 'e.g. take with warm water',
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: const TextStyle(color: AppColors.danger)),
          ],
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _add,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add to Rx'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.red,
                foregroundColor: AppColors.onRed,
                shape: const StadiumBorder(),
                minimumSize: const Size.fromHeight(50),
                textStyle: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
