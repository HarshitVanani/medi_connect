import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/date_utils.dart';
import '../../shared/widgets/app_background.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/primary_button.dart';
import '../appointments/data/appointment.dart';
import '../auth/data/auth_service.dart';
import 'transcript_model.dart';
import 'transcript_repository.dart';

class _Lang {
  final String name;
  final String code;
  const _Lang(this.name, this.code);
}

const List<_Lang> _langs = [
  _Lang('English', 'en_IN'),
  _Lang('हिन्दी Hindi', 'hi_IN'),
  _Lang('ગુજરાતી Gujarati', 'gu_IN'),
  _Lang('मराठी Marathi', 'mr_IN'),
  _Lang('বাংলা Bengali', 'bn_IN'),
  _Lang('தமிழ் Tamil', 'ta_IN'),
  _Lang('తెలుగు Telugu', 'te_IN'),
];

/// Full-screen recording page for one appointment's consultation.
class TranscriptRecordPage extends StatefulWidget {
  final Appointment appointment;

  const TranscriptRecordPage({super.key, required this.appointment});

  @override
  State<TranscriptRecordPage> createState() => _TranscriptRecordPageState();
}

class _TranscriptRecordPageState extends State<TranscriptRecordPage> {
  final SpeechToText _speech = SpeechToText();
  final TextEditingController _ctrl = TextEditingController();

  bool _ready = false;
  bool _listening = false;
  bool _saving = false;
  String _status = 'Preparing microphone…';
  String _committed = '';
  _Lang _lang = _langs.first;
  List<_Lang> _available = _langs;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _speech.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    bool ok = false;
    try {
      ok = await _speech.initialize(onStatus: _onStatus, onError: _onError);
    } catch (_) {}

    if (!mounted) return;
    if (!ok) {
      setState(() {
        _status =
            'Microphone not available. Allow the microphone permission and try again.';
      });
      return;
    }

    final locales = await _speech.locales();
    final available = locales.map((l) => l.localeId.replaceAll('-', '_')).toSet();
    final supported = _langs.where((l) => available.contains(l.code)).toList();

    if (!mounted) return;
    setState(() {
      _ready = true;
      _available = supported.isEmpty ? _langs : supported;
      _lang = _available.first;
      _status = 'Tap the mic button when ready. Keep the phone near you.';
    });
  }

  void _onStatus(String s) {
    if (!mounted) return;
    if (s == 'done' || s == 'notListening') {
      setState(() {
        _listening = false;
        _committed = _ctrl.text;
        _status = 'Paused. Tap the mic to continue recording.';
      });
    }
  }

  void _onError(SpeechRecognitionError e) {
    if (!mounted) return;
    setState(() {
      _listening = false;
      _status = e.errorMsg == 'error_no_match' || e.errorMsg == 'error_speech_timeout'
          ? 'Nothing heard. Tap the mic and try again.'
          : 'Error: ${e.errorMsg}. Tap the mic to retry.';
    });
  }

  Future<void> _toggle() async {
    if (!_ready) { await _init(); return; }
    if (_listening) { await _speech.stop(); return; }

    _committed = _ctrl.text;
    setState(() {
      _listening = true;
      _status = 'Recording… speak clearly near the phone.';
    });

    await _speech.listen(
      onResult: _onResult,
      localeId: _lang.code,
      listenFor: const Duration(minutes: 30),
      pauseFor: const Duration(seconds: 8),
      listenOptions: SpeechListenOptions(
        partialResults: true,
        listenMode: ListenMode.dictation,
        cancelOnError: true,
      ),
    );
  }

  void _onResult(SpeechRecognitionResult r) {
    final sep = _committed.isEmpty || _committed.endsWith('\n') ? '' : ' ';
    final full = '$_committed$sep${r.recognizedWords}';
    _ctrl.value = TextEditingValue(
      text: full,
      selection: TextSelection.collapsed(offset: full.length),
    );
  }

  Future<void> _save() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nothing to save yet.')),
      );
      return;
    }
    final user = AuthService.instance.currentUser;
    if (user == null) return;

    setState(() => _saving = true);
    try {
      await TranscriptRepository.instance.save(Transcript(
        appointmentId: widget.appointment.id,
        patientUid: user.uid,
        doctorUid: widget.appointment.doctorUid,
        doctorName: widget.appointment.doctorName,
        doctorSpeciality: widget.appointment.doctorSpeciality,
        patientName: widget.appointment.patientName,
        date: widget.appointment.date,
        text: text,
      ));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Transcript saved to your Care Plan!'),
          backgroundColor: AppColors.success,
        ),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save: $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _copy() async {
    if (_ctrl.text.trim().isEmpty) return;
    await Clipboard.setData(ClipboardData(text: _ctrl.text));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Copied to clipboard')));
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    final Appointment a = widget.appointment;

    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: Column(
            children: [
              // Header
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 24, 0),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.arrow_back_rounded,
                          color: AppColors.ink),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(a.doctorName,
                              style: t.titleMedium?.copyWith(
                                  color: AppColors.ink,
                                  fontWeight: FontWeight.w600)),
                          Text(
                              '${a.doctorSpeciality} · ${prettyDate(a.date)}',
                              style: t.bodySmall
                                  ?.copyWith(color: AppColors.inkMuted)),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: _copy,
                      icon: const Icon(Icons.copy_rounded,
                          color: AppColors.navIcon),
                      tooltip: 'Copy text',
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: AppColors.line),
              // Language picker
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: AppCard(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<_Lang>(
                      value: _available.contains(_lang)
                          ? _lang
                          : _available.first,
                      isExpanded: true,
                      icon: const Icon(Icons.expand_more_rounded,
                          color: AppColors.red),
                      items: [
                        for (final l in _available)
                          DropdownMenuItem(value: l, child: Text(l.name)),
                      ],
                      onChanged: _listening
                          ? null
                          : (l) {
                              if (l != null) setState(() => _lang = l);
                            },
                    ),
                  ),
                ),
              ),
              // Text area
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                  child: AppCard(
                    child: SingleChildScrollView(
                      child: TextField(
                      controller: _ctrl,
                      // No `expands` — it crashes when any min/maxLines is
                      // set (including via theme). Grows with the text instead.
                      minLines: 10,
                      maxLines: null,
                      keyboardType: TextInputType.multiline,
                      decoration: const InputDecoration(
                        hintText:
                            'The conversation will appear here as you speak.\nYou can also type or edit directly.',
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        filled: false,
                      ),
                      textAlignVertical: TextAlignVertical.top,
                    ),
                    ),
                  ),
                ),
              ),
              // Status
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(_status,
                    textAlign: TextAlign.center,
                    style: t.bodySmall?.copyWith(color: AppColors.inkMuted)),
              ),
              const SizedBox(height: 10),
              // Mic button
              GestureDetector(
                onTap: _toggle,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  width: _listening ? 88 : 72,
                  height: _listening ? 88 : 72,
                  decoration: BoxDecoration(
                    color: AppColors.red,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.red
                            .withValues(alpha: _listening ? 0.45 : 0.2),
                        blurRadius: _listening ? 24 : 12,
                        spreadRadius: _listening ? 4 : 0,
                      ),
                    ],
                  ),
                  child: Icon(
                    _listening ? Icons.stop_rounded : Icons.mic_rounded,
                    color: AppColors.onRed,
                    size: 34,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              // Save button
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                child: PrimaryButton(
                  label: 'Save to Care Plan',
                  icon: Icons.save_rounded,
                  loading: _saving,
                  onPressed: _saving ? null : _save,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
