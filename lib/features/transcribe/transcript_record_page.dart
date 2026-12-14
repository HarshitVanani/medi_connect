import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/date_utils.dart';
import '../../shared/widgets/app_background.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/dictate_button.dart';
import '../../shared/widgets/primary_button.dart';
import '../appointments/data/appointment.dart';
import '../auth/data/auth_service.dart';
import 'continuous_speech.dart';
import 'medical_text.dart';
import 'medical_text_indic.dart';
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
///
/// Listens continuously (restarts by itself after pauses), corrects medical
/// words in English, shows every automatic fix (with Undo) and suggestions
/// for words it was not sure about (tap to apply).
class TranscriptRecordPage extends StatefulWidget {
  final Appointment appointment;

  const TranscriptRecordPage({super.key, required this.appointment});

  @override
  State<TranscriptRecordPage> createState() => _TranscriptRecordPageState();
}

class _TranscriptRecordPageState extends State<TranscriptRecordPage> {
  late final ContinuousSpeech _speech = ContinuousSpeech(
    onPartial: _onPartial,
    onFinal: _onFinal,
    onState: _onState,
  );
  final TextEditingController _ctrl = TextEditingController();

  bool _ready = false;
  bool _recording = false;
  bool _saving = false;
  String _status = 'Preparing microphone…';
  String _committed = '';
  String _partial = '';
  DateTime? _lastFinal;
  _Lang _lang = _langs.first;
  List<_Lang> _available = _langs;
  final List<MedicalFix> _fixes = <MedicalFix>[];
  final List<MedicalSuggestion> _suggestions = <MedicalSuggestion>[];

  bool get _english => _lang.code == 'en_IN';

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _speech.dispose();
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    final bool ok = await Dictation.ensureReady();
    if (!mounted) return;
    if (!ok) {
      setState(() => _status = 'Microphone not available. Allow the microphone permission and try again.');
      return;
    }
    List<_Lang> supported = <_Lang>[];
    try {
      final available = (await Dictation.speech.locales()).map((l) => l.localeId.replaceAll('-', '_')).toSet();
      supported = _langs.where((l) => available.contains(l.code)).toList();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _ready = true;
      _available = supported.isEmpty ? _langs : supported;
      _lang = _available.first;
      _status = 'Tap the mic when the consultation starts. It keeps listening until you tap stop.';
    });
  }

  void _show() {
    final String sep = _committed.isEmpty || _committed.endsWith('\n') ? '' : ' ';
    final String full = _partial.isEmpty ? _committed : '$_committed$sep$_partial';
    _ctrl.value = TextEditingValue(text: full, selection: TextSelection.collapsed(offset: full.length));
  }

  void _onPartial(String words) {
    if (!mounted) return;
    _partial = words;
    _show();
  }

  void _onFinal(String words) {
    if (!mounted) return;
    String text = words;
    final bool indic = _lang.code == 'hi_IN' || _lang.code == 'gu_IN';
    if (_english || indic) {
      final MedicalTextResult r = _english ? MedicalText.correct(words) : MedicalTextIndic.correct(words);
      text = r.text;
      _fixes.insertAll(0, r.fixes.where((MedicalFix f) => f.fixed != 'follow-up'));
      if (_fixes.length > 12) _fixes.removeRange(12, _fixes.length);
      for (final MedicalSuggestion sg in r.suggestions) {
        if (!_suggestions.any((MedicalSuggestion x) => x.heard == sg.heard)) _suggestions.insert(0, sg);
      }
    }
    // A long silence starts a new paragraph.
    final DateTime now = DateTime.now();
    final bool newPara = _lastFinal != null && now.difference(_lastFinal!) > const Duration(seconds: 6);
    _lastFinal = now;
    final String sep = _committed.isEmpty ? '' : (newPara ? '\n' : ' ');
    setState(() {
      _committed = '$_committed$sep$text';
      _partial = '';
    });
    _show();
  }

  void _onState(SpeechState st, String? message) {
    if (!mounted) return;
    setState(() {
      switch (st) {
        case SpeechState.listening:
          _recording = true;
          _status = 'Recording… it keeps listening through pauses. Keep the phone between you and the doctor.';
        case SpeechState.reconnecting:
          _status = message ?? 'Reconnecting…';
        case SpeechState.paused:
          _recording = false;
          _status = 'Paused. Tap the mic to continue. You can edit the text now.';
        case SpeechState.unavailable:
          _recording = false;
          _status = message ?? 'Speech recognition is not available.';
      }
    });
  }

  Future<void> _toggle() async {
    if (!_ready) {
      await _init();
      return;
    }
    if (_speech.isOn) {
      await _speech.stop();
      return;
    }
    _committed = _ctrl.text; // keep any typing done while paused
    _partial = '';
    _lastFinal = null;
    await _speech.start(_lang.code);
  }

  /// Replaces the last whole-word occurrence of [from] with [to].
  void _replaceLast(String from, String to) {
    final String text = _ctrl.text;
    final RegExp re = RegExp('(?<![A-Za-z0-9])${RegExp.escape(from)}(?![A-Za-z0-9])');
    final List<RegExpMatch> all = re.allMatches(text).toList();
    if (all.isEmpty) return;
    final RegExpMatch m = all.last;
    final String next = text.replaceRange(m.start, m.end, to);
    _committed = next;
    _partial = '';
    _show();
  }

  void _undoFix(MedicalFix f) {
    _replaceLast(f.fixed, f.heard);
    setState(() => _fixes.remove(f));
  }

  void _applySuggestion(MedicalSuggestion sg) {
    _replaceLast(sg.heard, sg.suggestion);
    setState(() => _suggestions.remove(sg));
  }

  Future<void> _save() async {
    if (_speech.isOn) await _speech.stop();
    final text = _ctrl.text.trim();
    if (text.isEmpty) {
      if (!mounted) return;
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
          content: Text('Consultation transcript saved to your Care Plan.'),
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

  Widget _fixesBar() {
    if (_fixes.isEmpty && _suggestions.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          for (final MedicalSuggestion sg in _suggestions)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ActionChip(
                avatar: const Icon(Icons.help_outline_rounded, size: 16, color: Color(0xFFB7791F)),
                label: Text('${sg.heard} → ${sg.suggestion}?'),
                onPressed: () => _applySuggestion(sg),
                backgroundColor: const Color(0x1AE0A21B),
                side: const BorderSide(color: Color(0x66E0A21B)),
              ),
            ),
          for (final MedicalFix f in _fixes)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: InputChip(
                avatar: const Icon(Icons.auto_fix_high_rounded, size: 16, color: AppColors.success),
                label: Text('${f.heard} → ${f.fixed}'),
                deleteIcon: const Icon(Icons.undo_rounded, size: 16),
                deleteButtonTooltipMessage: 'Undo this correction',
                onDeleted: () => _undoFix(f),
                backgroundColor: AppColors.surface,
                side: const BorderSide(color: AppColors.line),
              ),
            ),
        ],
      ),
    );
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
                      onChanged: _recording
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
                      readOnly: _recording,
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
              _fixesBar(),
              if (_fixes.isNotEmpty || _suggestions.isNotEmpty) const SizedBox(height: 6),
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
                  width: _recording ? 88 : 72,
                  height: _recording ? 88 : 72,
                  decoration: BoxDecoration(
                    color: AppColors.red,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.red
                            .withValues(alpha: _recording ? 0.45 : 0.2),
                        blurRadius: _recording ? 24 : 12,
                        spreadRadius: _recording ? 4 : 0,
                      ),
                    ],
                  ),
                  child: Icon(
                    _recording ? Icons.stop_rounded : Icons.mic_rounded,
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
