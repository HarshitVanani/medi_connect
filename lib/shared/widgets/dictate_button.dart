import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../core/theme/app_colors.dart';
import '../../features/transcribe/medical_text.dart';
import '../../features/transcribe/medical_text_indic.dart';

/// Language used by every [DictateButton] on screen.
class Dictation {
  Dictation._();

  static const Map<String, String> languages = <String, String>{
    'en_IN': 'English',
    'hi_IN': 'हिंदी',
    'gu_IN': 'ગુજરાતી',
  };

  static final ValueNotifier<String> locale = ValueNotifier<String>('en_IN');

  // One recogniser for the whole app: only one field listens at a time.
  static final SpeechToText speech = SpeechToText();
  static bool _ready = false;

  /// Whoever is listening (e.g. the consultation transcriber) gets the
  /// recogniser's status ("listening", "done"…) and errors here.
  static void Function(String status)? onStatus;
  static void Function(SpeechRecognitionError error)? onError;

  static Future<bool> ensureReady() async {
    if (_ready) return true;
    try {
      _ready = await speech.initialize(
        onStatus: (String s) => onStatus?.call(s),
        onError: (SpeechRecognitionError e) => onError?.call(e),
      );
    } catch (e) {
      debugPrint('MEDICONNECT ERROR (dictation init): $e');
      _ready = false;
    }
    return _ready;
  }
}

/// Small row of chips to pick the dictation language.
class DictationLanguageChips extends StatelessWidget {
  final Color accent;

  const DictationLanguageChips({super.key, this.accent = AppColors.red});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: Dictation.locale,
      builder: (context, current, _) => Wrap(
        spacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const Icon(Icons.mic_none_rounded, size: 16, color: AppColors.inkMuted),
          for (final MapEntry<String, String> e in Dictation.languages.entries)
            ChoiceChip(
              label: Text(e.value),
              selected: current == e.key,
              onSelected: (_) => Dictation.locale.value = e.key,
              selectedColor: accent.withValues(alpha: 0.15),
              labelStyle: TextStyle(
                fontSize: 12,
                color: current == e.key ? accent : AppColors.inkMuted,
                fontWeight: FontWeight.w600,
              ),
              side: const BorderSide(color: AppColors.line),
              showCheckmark: false,
              visualDensity: VisualDensity.compact,
            ),
        ],
      ),
    );
  }
}

/// Mic button that types what the doctor says into [controller].
/// Put it in a TextField's `suffixIcon`. Tap to start, tap again to stop.
/// Text is appended, so the doctor can dictate in parts and edit by hand.
class DictateButton extends StatefulWidget {
  final TextEditingController controller;
  final Color accent;

  const DictateButton({
    super.key,
    required this.controller,
    this.accent = AppColors.red,
  });

  @override
  State<DictateButton> createState() => _DictateButtonState();
}

class _DictateButtonState extends State<DictateButton> {
  bool _listening = false;
  String _before = '';

  Future<void> _toggle() async {
    final SpeechToText s = Dictation.speech;
    if (_listening) {
      await s.stop();
      if (mounted) setState(() => _listening = false);
      return;
    }
    final bool ok = await Dictation.ensureReady();
    if (!ok) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Speech recognition is not available. Allow microphone access in Settings.'),
        ));
      }
      return;
    }
    if (s.isListening) await s.stop(); // another field was listening
    _before = widget.controller.text;
    setState(() => _listening = true);
    await s.listen(
      onResult: _onResult,
      localeId: Dictation.locale.value,
      listenFor: const Duration(minutes: 5),
      pauseFor: const Duration(seconds: 5),
      listenOptions: SpeechListenOptions(
        partialResults: true,
        listenMode: ListenMode.dictation,
        cancelOnError: true,
      ),
    );
  }

  void _onResult(SpeechRecognitionResult r) {
    if (!mounted) return;
    final String sep = _before.isEmpty || _before.endsWith(' ') || _before.endsWith('\n') ? '' : ' ';
    // English: fix medical words, doses and abbreviations once the stretch is final.
    final String loc = Dictation.locale.value;
    final String words = !r.finalResult
        ? r.recognizedWords
        : loc == 'en_IN'
            ? MedicalText.correct(r.recognizedWords).text
            : (loc == 'hi_IN' || loc == 'gu_IN')
                ? MedicalTextIndic.correct(r.recognizedWords).text
                : r.recognizedWords;
    final String full = '$_before$sep$words';
    widget.controller.value = TextEditingValue(
      text: full,
      selection: TextSelection.collapsed(offset: full.length),
    );
    if (r.finalResult) setState(() => _listening = false);
  }

  @override
  void dispose() {
    if (_listening) Dictation.speech.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: _listening ? 'Stop dictation' : 'Dictate',
      onPressed: _toggle,
      icon: Icon(
        _listening ? Icons.stop_circle_rounded : Icons.mic_rounded,
        color: _listening ? widget.accent : AppColors.inkMuted,
      ),
    );
  }
}
