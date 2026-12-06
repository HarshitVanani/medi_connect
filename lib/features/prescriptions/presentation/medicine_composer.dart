import 'package:flutter/material.dart';

import '../../../core/data/medicine_catalog.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/medicine_search.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/option_chips.dart';
import '../data/prescription.dart';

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

  const MedicineComposer({super.key, required this.usage, required this.onAdd});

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
      setState(() => _error = 'Type a medicine name first.');
      return;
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
    });
  }

  Widget _label(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: AppColors.creamMuted,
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

    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'ADD MEDICINE',
            style: t.labelSmall?.copyWith(
              color: AppColors.coral,
              letterSpacing: 1.6,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              hintText: 'Start typing, e.g. para, amox, pan...',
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
                color: const Color(0x33000000),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.glassBorder),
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
                        color: AppColors.cream,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: sub.isEmpty
                        ? null
                        : Text(
                            sub,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: AppColors.creamMuted),
                          ),
                    trailing: used > 0
                        ? const Text(
                            'FREQUENT',
                            style: TextStyle(
                              color: AppColors.coral,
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
              'Not in the list? Keep typing and add it as written.',
              style: t.bodySmall?.copyWith(color: AppColors.creamMuted),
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
          _label('FREQUENCY  (morning - afternoon - night)'),
          OptionChips(
            options: _frequencies,
            selected: _frequency,
            onSelected: (String f) => setState(() => _frequency = f),
          ),
          _label('DURATION'),
          OptionChips(
            options: _durations.map(_durationLabel).toList(),
            selected: _durationLabel(_duration),
            onSelected: (String label) => setState(() {
              _duration = _durations.firstWhere(
                (int d) => _durationLabel(d) == label,
              );
            }),
          ),
          _label('WHEN TO TAKE'),
          OptionChips(
            options: _timings,
            selected: _timing,
            onSelected: (String s) => setState(() => _timing = s),
          ),
          _label('NOTES (OPTIONAL)'),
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
              label: const Text('Add to prescription'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.coral,
                foregroundColor: AppColors.navy,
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
