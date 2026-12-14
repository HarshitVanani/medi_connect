import 'dart:async';
import 'dart:math' as math;

import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../shared/widgets/dictate_button.dart';

enum SpeechState { listening, paused, reconnecting, unavailable }

/// Keeps listening for a whole consultation.
///
/// Android's recogniser stops by itself after a few seconds of silence (or
/// about a minute of speech). Without help, everything said until the next
/// tap is lost. This class restarts it straight away, hands over every
/// finished stretch of speech, and keeps the screen awake while recording.
class ContinuousSpeech {
  final void Function(String words) onPartial; // words still being heard
  final void Function(String words) onFinal; // a finished stretch of speech
  final void Function(SpeechState state, String? message) onState;

  ContinuousSpeech({required this.onPartial, required this.onFinal, required this.onState});

  final SpeechToText _s = Dictation.speech;
  bool _on = false;
  String _partial = '';
  String _locale = 'en_IN';
  int _fails = 0;
  Timer? _restart;

  bool get isOn => _on;

  Future<bool> start(String localeId) async {
    _locale = localeId;
    final bool ok = await Dictation.ensureReady();
    if (!ok) {
      onState(SpeechState.unavailable,
          'Speech recognition is not available. Allow the microphone permission and try again.');
      return false;
    }
    Dictation.onStatus = _status;
    Dictation.onError = _error;
    if (_s.isListening) await _s.stop(); // another field was listening
    _on = true;
    _fails = 0;
    WakelockPlus.enable().catchError((Object _) {});
    onState(SpeechState.listening, null);
    await _listen();
    return true;
  }

  Future<void> stop() async {
    _on = false;
    _restart?.cancel();
    try {
      await _s.stop();
    } catch (_) {}
    _flush();
    WakelockPlus.disable().catchError((Object _) {});
    onState(SpeechState.paused, null);
  }

  void dispose() {
    _on = false;
    _restart?.cancel();
    try {
      _s.cancel();
    } catch (_) {}
    if (Dictation.onStatus == _status) Dictation.onStatus = null;
    if (Dictation.onError == _error) Dictation.onError = null;
    WakelockPlus.disable().catchError((Object _) {});
  }

  Future<void> _listen() async {
    if (!_on || _s.isListening) return;
    try {
      await _s.listen(
        onResult: _result,
        localeId: _locale,
        listenFor: const Duration(minutes: 10),
        pauseFor: const Duration(seconds: 20),
        listenOptions: SpeechListenOptions(
          partialResults: true,
          listenMode: ListenMode.dictation,
          cancelOnError: false,
        ),
      );
    } catch (_) {
      _fails++;
      _scheduleRestart();
    }
  }

  void _result(SpeechRecognitionResult r) {
    _fails = 0;
    if (r.finalResult) {
      _partial = '';
      final String w = r.recognizedWords.trim();
      if (w.isNotEmpty) onFinal(w);
      onPartial('');
    } else {
      _partial = r.recognizedWords;
      onPartial(_partial);
    }
  }

  /// Keeps words that were heard but never marked final.
  void _flush() {
    final String w = _partial.trim();
    _partial = '';
    if (w.isNotEmpty) {
      onFinal(w);
      onPartial('');
    }
  }

  void _status(String s) {
    if (s == 'listening') {
      if (_on) onState(SpeechState.listening, null);
    } else if (s == 'done' || s == 'notListening') {
      _flush();
      if (_on) _scheduleRestart();
    }
  }

  void _error(SpeechRecognitionError e) {
    const Set<String> fatal = <String>{
      'error_permission', 'error_insufficient_permissions', 'error_language_not_supported',
      'error_language_unavailable',
    };
    if (fatal.contains(e.errorMsg)) {
      _on = false;
      _flush();
      WakelockPlus.disable().catchError((Object _) {});
      onState(SpeechState.unavailable, e.errorMsg.contains('language')
          ? 'This language is not available for speech recognition on this phone.'
          : 'Microphone permission is needed. Allow it in Settings and try again.');
      return;
    }
    if (e.errorMsg.contains('network') || e.errorMsg == 'error_server') {
      onState(SpeechState.reconnecting, 'Weak internet: still trying to listen…');
    }
    // Silence ("no match", "speech timeout") and busy errors: just listen again.
    _fails++;
    _flush();
    if (_on) _scheduleRestart();
  }

  void _scheduleRestart() {
    _restart?.cancel();
    final int ms = _fails <= 1 ? 250 : math.min(3000, 400 * _fails);
    _restart = Timer(Duration(milliseconds: ms), _listen);
  }
}
