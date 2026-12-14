import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../explainer/explain_lang.dart';
import 'xray_ai.dart';
import 'xray_crop.dart';
import 'xray_result.dart';
import 'xray_widgets.dart';

/// Doctor: crop the X-ray film, run the X-ray AI, look at the findings and
/// heatmaps, then approve (patient sees it after review) or keep it private.
class XrayAiPage extends StatefulWidget {
  final List<Uint8List> pages;
  final int initialPage;

  const XrayAiPage({super.key, required this.pages, this.initialPage = 0});

  @override
  State<XrayAiPage> createState() => _XrayAiPageState();
}

class _XrayAiPageState extends State<XrayAiPage> {
  late int _page = widget.initialPage.clamp(0, widget.pages.length - 1);
  bool _cropping = true;
  bool _running = false;
  Uint8List? _read; // the image the AI actually read (cropped)
  XrayAiResult? _result;
  String? _error;
  String? _selectedKey; // finding whose heatmap is on screen

  /// Doctor decides what the patient sees (AI suggestion pre-selected).
  Future<void> _decide(XrayAiResult r) async {
    final ({String outcome, String reason}) sug = XrayOutcome.suggest(r);
    String choice = sug.outcome;
    bool share = false;
    final XrayFinding? marked = r.finding(_selectedKey);
    final XrayAiResult? out = await showModalBottomSheet<XrayAiResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      showDragHandle: true,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, StateSetter setSheet) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('What should the patient see?',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.ink)),
                const SizedBox(height: 4),
                const Text(
                  'The patient sees only this card and your note, after you mark the report reviewed. '
                  'No percentages, no AI findings list.',
                  style: TextStyle(fontSize: 12.5, color: AppColors.inkMuted, height: 1.35),
                ),
                const SizedBox(height: 12),
                for (final String o in XrayOutcome.all)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => setSheet(() => choice = o),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: choice == o ? outcomeColor(o).withValues(alpha: 0.10) : AppColors.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: choice == o ? outcomeColor(o) : AppColors.line,
                            width: choice == o ? 2 : 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(outcomeIcon(o), color: outcomeColor(o)),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(XrayOutcome.doctorLabel(o),
                                      style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
                                  Text('Patient sees: "${XrayOutcome.title(o, ExplainLang.en)}"',
                                      style: const TextStyle(fontSize: 12, color: AppColors.inkMuted)),
                                ],
                              ),
                            ),
                            if (o == sug.outcome)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppColors.creamDeep,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Text('AI suggests',
                                    style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: AppColors.ink)),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                if (marked != null && marked.band != XrayBand.unlikely)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: share,
                    activeThumbColor: AppColors.red,
                    onChanged: (bool v) => setSheet(() => share = v),
                    title: const Text('Show the patient the marked area'),
                    subtitle: Text('Heatmap of "${XrayText.name(marked.key, ExplainLang.en)}", '
                        'shown as "Area your doctor marked".'),
                  ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: () => Navigator.pop(
                      ctx, r.withOutcome(choice, sharedKey: share ? marked?.key : null)),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.red,
                    foregroundColor: AppColors.onRed,
                    shape: const StadiumBorder(),
                    minimumSize: const Size.fromHeight(50),
                  ),
                  child: const Text('Save'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(ctx, r.withOutcome(null)),
                  style: TextButton.styleFrom(foregroundColor: AppColors.inkMuted),
                  child: const Text('Keep the AI private (patient sees only your note)'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (out != null && mounted) Navigator.of(context).pop(out);
  }

  Future<void> _run(List<double>? crop) async {
    setState(() {
      _cropping = false;
      _running = true;
      _error = null;
      _result = null;
    });
    await Future<void>.delayed(const Duration(milliseconds: 50)); // let the spinner draw
    try {
      final Uint8List src = widget.pages[_page];
      final Uint8List bytes = crop == null ? src : await cropXray(src, crop);
      final XrayAiResult r = (await XrayAi.instance.analyze(bytes, page: _page)).withCrop(crop);
      if (!mounted) return;
      final List<XrayFinding> d = r.details;
      setState(() {
        _read = bytes;
        _result = r;
        _running = false;
        _selectedKey = d.isNotEmpty && d.first.band == XrayBand.likely ? d.first.key : null;
      });
    } catch (e) {
      debugPrint('MEDICONNECT ERROR (xray ai): $e');
      if (!mounted) return;
      setState(() {
        _running = false;
        _error = 'The X-ray AI could not run on this phone.\n$e';
      });
    }
  }

  void _recrop() => setState(() {
        _cropping = true;
        _result = null;
        _error = null;
      });

  @override
  Widget build(BuildContext context) {
    final XrayAiResult? r = _result;
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: AppBar(
        backgroundColor: AppColors.white,
        surfaceTintColor: AppColors.white,
        title: Text(_cropping ? 'Crop to the chest (CXR)' : 'AI-assisted CXR reading'),
        actions: [
          if (!_cropping && !_running)
            TextButton.icon(
              onPressed: _recrop,
              icon: const Icon(Icons.crop_rounded, size: 18),
              label: const Text('Crop again'),
              style: TextButton.styleFrom(foregroundColor: AppColors.red),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (widget.pages.length > 1)
              SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  children: [
                    for (int i = 0; i < widget.pages.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text('Page ${i + 1}'),
                          selected: _page == i,
                          showCheckmark: false,
                          selectedColor: AppColors.red,
                          labelStyle: TextStyle(
                            color: _page == i ? AppColors.onRed : AppColors.ink,
                            fontWeight: FontWeight.w600,
                          ),
                          onSelected: _running
                              ? null
                              : (_) => setState(() {
                                    _page = i;
                                    _cropping = true;
                                    _result = null;
                                    _error = null;
                                  }),
                        ),
                      ),
                  ],
                ),
              ),
            Expanded(
              child: _cropping
                  ? XrayCropper(
                      key: ValueKey<int>(_page),
                      image: widget.pages[_page],
                      onCrop: _run,
                    )
                  : _running
                      ? const Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CircularProgressIndicator(color: AppColors.red),
                              SizedBox(height: 14),
                              Text('Analysing the CXR on this phone…',
                                  style: TextStyle(color: AppColors.inkMuted)),
                            ],
                          ),
                        )
                      : _error != null
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(28),
                                child: Text(_error!,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(color: AppColors.inkMuted)),
                              ),
                            )
                          : r == null
                              ? const SizedBox.shrink()
                              : XrayResultsView(
                                  result: r,
                                  image: _read,
                                  imageIsCropped: true,
                                  asDoctor: true,
                                  onSelected: (String? k) => _selectedKey = k,
                                ),
            ),
            if (!_cropping && r != null && r.isChest)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
                child: FilledButton.icon(
                  onPressed: () => _decide(r),
                  icon: const Icon(Icons.arrow_forward_rounded),
                  label: const Text('Next: what the patient sees'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.red,
                    foregroundColor: AppColors.onRed,
                    shape: const StadiumBorder(),
                    minimumSize: const Size.fromHeight(50),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
