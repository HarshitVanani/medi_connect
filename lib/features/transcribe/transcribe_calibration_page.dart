import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_colors.dart';
import 'continuous_speech.dart';
import 'medical_text.dart';

/// Measures the transcriber with YOUR voice, phone and room: read a short
/// consultation aloud; the app compares what it heard with the script, word
/// by word, before and after the medical correction.
class TranscribeCalibrationPage extends StatefulWidget {
  const TranscribeCalibrationPage({super.key});

  @override
  State<TranscribeCalibrationPage> createState() => _TranscribeCalibrationPageState();
}

const String _script =
    'Doctor, I have had fever and cough for three days. My throat is painful and I feel weak. '
    'The doctor said it is viral pharyngitis. Take paracetamol 650, one zero one, after food for three days, '
    'and cetirizine 10 mg at night. Get a CBC done and come for follow-up after five days.';

const Map<String, String> _numWords = <String, String>{
  'zero': '0', 'one': '1', 'two': '2', 'three': '3', 'four': '4', 'five': '5', 'six': '6',
  'seven': '7', 'eight': '8', 'nine': '9', 'ten': '10',
};

List<String> _norm(String s) {
  String x = s.toLowerCase().replaceAll('-', ' ');
  x = x.replaceAll(RegExp(r'[^a-z0-9. ]'), ' ');
  x = x.replaceAll(RegExp(r'(?<!\d)\.|\.(?!\d)'), ' ');
  x = x.replaceAllMapped(RegExp(r'([a-z])(\d)'), (Match m) => '${m[1]} ${m[2]}');
  x = x.replaceAllMapped(RegExp(r'(\d)([a-z])'), (Match m) => '${m[1]} ${m[2]}');
  return x.split(RegExp(r'\s+')).where((String t) => t.isNotEmpty).map((String t) => _numWords[t] ?? t).toList();
}

class _Diff {
  final int errors;
  final int words;
  final List<String> misses; // "said → heard"

  const _Diff(this.errors, this.words, this.misses);

  double get accuracy => words == 0 ? 0 : (1 - errors / words).clamp(0.0, 1.0);
}

/// Word-level edit distance with the list of differences.
_Diff _compare(String ref, String hyp) {
  final List<String> r = _norm(ref), h = _norm(hyp);
  final List<List<int>> d = List<List<int>>.generate(r.length + 1, (int i) => List<int>.filled(h.length + 1, 0));
  for (int i = 0; i <= r.length; i++) {
    d[i][0] = i;
  }
  for (int j = 0; j <= h.length; j++) {
    d[0][j] = j;
  }
  for (int i = 1; i <= r.length; i++) {
    for (int j = 1; j <= h.length; j++) {
      final int sub = d[i - 1][j - 1] + (r[i - 1] == h[j - 1] ? 0 : 1);
      d[i][j] = [d[i - 1][j] + 1, d[i][j - 1] + 1, sub].reduce((int a, int b) => a < b ? a : b);
    }
  }
  final List<String> misses = <String>[];
  int i = r.length, j = h.length;
  while (i > 0 || j > 0) {
    if (i > 0 && j > 0 && d[i][j] == d[i - 1][j - 1] + (r[i - 1] == h[j - 1] ? 0 : 1)) {
      if (r[i - 1] != h[j - 1]) misses.add('${r[i - 1]} → ${h[j - 1]}');
      i--;
      j--;
    } else if (i > 0 && d[i][j] == d[i - 1][j] + 1) {
      misses.add('${r[i - 1]} → (missed)');
      i--;
    } else {
      misses.add('(extra) → ${h[j - 1]}');
      j--;
    }
  }
  return _Diff(d[r.length][h.length], r.length, misses.reversed.toList());
}

class _TranscribeCalibrationPageState extends State<TranscribeCalibrationPage> {
  late final ContinuousSpeech _speech = ContinuousSpeech(
    onPartial: (String w) {
      if (mounted) setState(() => _partial = w);
    },
    onFinal: (String w) {
      if (mounted) setState(() => _heard = _heard.isEmpty ? w : '$_heard $w');
    },
    onState: (SpeechState s, String? msg) {
      if (mounted) {
        setState(() {
          _on = s == SpeechState.listening || s == SpeechState.reconnecting;
          _msg = msg;
        });
      }
    },
  );
  String _heard = '';
  String _partial = '';
  bool _on = false;
  String? _msg;
  _Diff? _raw;
  _Diff? _fixed;
  String _fixedText = '';

  @override
  void dispose() {
    _speech.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    if (_speech.isOn) {
      await _speech.stop();
      _score();
      return;
    }
    setState(() {
      _heard = '';
      _partial = '';
      _raw = null;
      _fixed = null;
    });
    await _speech.start('en_IN');
  }

  void _score() {
    final String heard = _heard.trim();
    if (heard.isEmpty) return;
    final String fixed = MedicalText.correct(heard).text;
    setState(() {
      _fixedText = fixed;
      _raw = _compare(_script, heard);
      _fixed = _compare(_script, fixed);
    });
  }

  String _report() {
    final _Diff? r = _raw, f = _fixed;
    if (r == null || f == null) return '';
    return 'MediConnect transcriber calibration\n'
        'Word accuracy: ${(r.accuracy * 100).toStringAsFixed(1)}% heard → '
        '${(f.accuracy * 100).toStringAsFixed(1)}% after medical correction\n'
        'Heard: $_heard\n'
        'Corrected: $_fixedText\n'
        'Still different: ${f.misses.join('; ')}';
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    final _Diff? r = _raw, f = _fixed;
    return Scaffold(
      appBar: AppBar(title: const Text('Calibrate transcriber')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        children: [
          Text(
            'Read this short consultation aloud at your normal speed, in the room where you see the doctor. '
            'Tap the mic to start and tap again when you finish.',
            style: t.bodyMedium?.copyWith(color: AppColors.inkMuted),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.line),
            ),
            child: Text(_script, style: t.titleMedium?.copyWith(height: 1.5)),
          ),
          const SizedBox(height: 18),
          Center(
            child: GestureDetector(
              onTap: _toggle,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                width: _on ? 84 : 72,
                height: _on ? 84 : 72,
                decoration: const BoxDecoration(color: AppColors.red, shape: BoxShape.circle),
                child: Icon(_on ? Icons.stop_rounded : Icons.mic_rounded, color: AppColors.onRed, size: 34),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: Text(_msg ?? (_on ? 'Listening… tap to finish' : 'Tap the mic and start reading'),
                style: t.bodySmall?.copyWith(color: AppColors.inkMuted)),
          ),
          if (_heard.isNotEmpty || _partial.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text('HEARD', style: t.labelSmall?.copyWith(color: AppColors.red, letterSpacing: 1.4, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text('$_heard ${_partial.isEmpty ? '' : _partial}'.trim(), style: t.bodyMedium),
          ],
          if (r != null && f != null) ...[
            const SizedBox(height: 18),
            Row(
              children: [
                _Big(label: 'Heard by the phone', value: '${(r.accuracy * 100).toStringAsFixed(1)}%'),
                const SizedBox(width: 12),
                _Big(label: 'After medical correction', value: '${(f.accuracy * 100).toStringAsFixed(1)}%', strong: true),
              ],
            ),
            const SizedBox(height: 14),
            Text('CORRECTED TEXT',
                style: t.labelSmall?.copyWith(color: AppColors.red, letterSpacing: 1.4, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(_fixedText, style: t.bodyMedium),
            if (f.misses.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text('STILL DIFFERENT (said → written)',
                  style: t.labelSmall?.copyWith(color: AppColors.inkMuted, letterSpacing: 1.4, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              for (final String m in f.misses) Text('• $m', style: t.bodyMedium),
            ],
            const SizedBox(height: 12),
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
        ],
      ),
    );
  }
}

class _Big extends StatelessWidget {
  final String label;
  final String value;
  final bool strong;

  const _Big({required this.label, required this.value, this.strong = false});

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: strong ? AppColors.creamDeep : AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value, style: t.headlineSmall?.copyWith(color: AppColors.red, fontWeight: FontWeight.w700)),
            Text(label, style: t.bodySmall?.copyWith(color: AppColors.ink)),
          ],
        ),
      ),
    );
  }
}
