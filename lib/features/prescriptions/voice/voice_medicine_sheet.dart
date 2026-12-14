import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/dictate_button.dart';
import 'voice_rx_parser.dart';

/// Opens the listening sheet and returns what was understood (or null).
/// [readThis]: a sentence to read aloud (used by the voice test).
Future<VoiceRxResult?> listenForMedicine(
  BuildContext context, {
  Map<String, int> usage = const <String, int>{},
  String? readThis,
}) {
  return showModalBottomSheet<VoiceRxResult>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (_) => _VoiceMedicineSheet(usage: usage, readThis: readThis),
  );
}

class _VoiceMedicineSheet extends StatefulWidget {
  final Map<String, int> usage;
  final String? readThis;

  const _VoiceMedicineSheet({required this.usage, this.readThis});

  @override
  State<_VoiceMedicineSheet> createState() => _VoiceMedicineSheetState();
}

class _VoiceMedicineSheetState extends State<_VoiceMedicineSheet> {
  String _words = '';
  List<String> _alternatives = <String>[];
  bool _listening = false;
  bool _done = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  @override
  void dispose() {
    if (_listening) Dictation.speech.stop();
    super.dispose();
  }

  Future<void> _start() async {
    final bool ok = await Dictation.ensureReady();
    if (!mounted) return;
    if (!ok) {
      setState(() => _error = 'Speech recognition is not available. Allow microphone access and try again.');
      return;
    }
    final SpeechToText s = Dictation.speech;
    if (s.isListening) await s.stop();
    setState(() {
      _listening = true;
      _done = false;
      _words = '';
      _alternatives = <String>[];
      _error = null;
    });
    await s.listen(
      onResult: _onResult,
      // Medicine names and doses are English, whatever language the notes use.
      localeId: 'en_IN',
      listenFor: const Duration(seconds: 30),
      pauseFor: const Duration(seconds: 3),
      listenOptions: SpeechListenOptions(
        partialResults: true,
        listenMode: ListenMode.dictation,
        cancelOnError: true,
      ),
    );
  }

  void _onResult(SpeechRecognitionResult r) {
    if (!mounted) return;
    setState(() {
      _words = r.recognizedWords;
      _alternatives = <String>[
        r.recognizedWords,
        ...r.alternates.map((SpeechRecognitionWords a) => a.recognizedWords),
      ];
    });
    if (r.finalResult) _finish();
  }

  Future<void> _stop() async {
    await Dictation.speech.stop();
    _finish();
  }

  void _finish() {
    if (_done || !mounted) return;
    if (_words.trim().isEmpty) {
      setState(() {
        _listening = false;
        _error = 'Nothing was heard. Tap the mic and try again.';
      });
      return;
    }
    _done = true;
    final VoiceRxResult r = VoiceRxParser.parseBest(_alternatives, usage: widget.usage);
    Navigator.of(context).pop(r);
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(24, 12, 24, 20 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: AppColors.line, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 16),
            Text('Dictate medication', style: t.titleLarge?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            if (widget.readThis != null) ...[
              Text('Read this aloud:', style: t.bodyMedium?.copyWith(color: AppColors.inkMuted)),
              const SizedBox(height: 6),
              Text('“${widget.readThis}”',
                  style: t.titleMedium?.copyWith(color: AppColors.ink, fontWeight: FontWeight.w600)),
            ] else
              Text(
                'Dictate drug, strength, frequency, duration and timing. For example: '
                '“Azithromycin 500, one zero zero, three days, before food”.',
                style: t.bodyMedium?.copyWith(color: AppColors.inkMuted),
              ),
            const SizedBox(height: 20),
            Center(
              child: GestureDetector(
                onTap: _listening ? _stop : _start,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  width: _listening ? 92 : 80,
                  height: _listening ? 92 : 80,
                  decoration: BoxDecoration(
                    color: _listening ? AppColors.red : AppColors.creamDeep,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    _listening ? Icons.mic_rounded : Icons.mic_none_rounded,
                    size: 40,
                    color: _listening ? AppColors.onRed : AppColors.red,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Center(
              child: Text(
                _listening ? 'Listening… tap to stop' : 'Tap the mic to speak',
                style: t.bodySmall?.copyWith(color: AppColors.inkMuted),
              ),
            ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              constraints: const BoxConstraints(minHeight: 56),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.line),
              ),
              child: Text(
                _words.isEmpty ? '…' : _words,
                style: t.bodyLarge?.copyWith(color: _words.isEmpty ? AppColors.inkMuted : AppColors.ink),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: const TextStyle(color: AppColors.danger)),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
                const Spacer(),
                FilledButton(
                  onPressed: _words.trim().isEmpty ? null : _stop,
                  style: FilledButton.styleFrom(backgroundColor: AppColors.red, shape: const StadiumBorder()),
                  child: const Text('Done'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
