import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/name_utils.dart';
import '../../auth/data/auth_service.dart';
import '../../explainer/explain_lang.dart';
import '../data/lab_summary.dart';
import '../data/lab_value.dart';
import '../data/medical_report.dart';
import '../data/report_repository.dart';
import '../../xray/xray_ai.dart';
import '../../xray/xray_ai_page.dart';
import '../../xray/xray_result.dart';
import '../../xray/xray_widgets.dart';
import 'lab_edit_page.dart';
import 'lab_results_view.dart';
import 'review_note_page.dart';
import 'report_widgets.dart';
import '../../../shared/widgets/responsive.dart';

/// Full-screen report: zoomable pages, the doctor's note, and (for the
/// doctor) "Mark reviewed". Whoever uploaded it can delete it.
class ReportViewerPage extends StatefulWidget {
  final MedicalReport report;
  final bool asDoctor;

  /// Patient's saved documents: every copy of this document shared with a
  /// doctor (shows each doctor's review; deleting removes them all).
  final List<MedicalReport>? shares;

  /// Care Plan: look only, no delete.
  final bool viewOnly;

  const ReportViewerPage({
    super.key,
    required this.report,
    required this.asDoctor,
    this.shares,
    this.viewOnly = false,
  });

  @override
  State<ReportViewerPage> createState() => _ReportViewerPageState();
}

class _ReportViewerPageState extends State<ReportViewerPage> {
  late final Future<List<Uint8List>> _pages =
      ReportRepository.instance.pages(widget.report.id);
  late MedicalReport _r = widget.report;
  int _page = 0;
  bool _busy = false;
  bool _resultsTab = true;

  /// Lab values are shown to the doctor, and to the patient once reviewed.
  bool get _showLab => _r.hasLabValues && (widget.asDoctor || _r.isReviewed);

  /// X-ray AI: always for the doctor; for the patient only once reviewed AND approved.
  bool get _showXray =>
      _r.xrayAi != null &&
      (widget.asDoctor ||
          (_r.isReviewed && _r.xrayAi!.approved && _r.xrayAi!.outcome != null && _r.xrayAi!.isChest));

  bool get _showResults => _showLab || _showXray;

  /// Doctor: run the two X-ray models on this phone, then approve or keep private.
  Future<void> _analyseXray() async {
    if (!XrayAi.supported) {
      await showDialog<void>(
        context: context,
        builder: (BuildContext c) => AlertDialog(
          title: const Text('X-ray AI runs on the phone'),
          content: const Text('The X-ray models run offline inside the MediConnect Android app. '
              'Open this report there to analyse it; the reading you save appears here too.'),
          actions: <Widget>[TextButton(onPressed: () => Navigator.of(c).pop(), child: const Text('OK'))],
        ),
      );
      return;
    }
    final NavigatorState nav = Navigator.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    List<Uint8List> pages;
    try {
      pages = await _pages;
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(AuthService.friendlyError(e))));
      return;
    }
    if (!mounted || pages.isEmpty) return;
    final XrayAiResult? res = await nav.push<XrayAiResult>(
      AppRoute<XrayAiResult>(
        builder: (_) => XrayAiPage(pages: pages, initialPage: _page.clamp(0, pages.length - 1)),
      ),
    );
    if (res == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await ReportRepository.instance.saveXrayAi(_r.id, res);
      if (!mounted) return;
      setState(() {
        _r = _r.withXray(res);
        _resultsTab = true;
        _busy = false;
      });
      messenger.showSnackBar(SnackBar(
        content: Text(res.approved
            ? 'Saved. The patient sees "${XrayOutcome.title(res.outcome!, ExplainLang.en)}" after you mark the report reviewed.'
            : 'AI reading saved for you only. The patient sees only your note.'),
      ));
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      messenger.showSnackBar(SnackBar(content: Text(AuthService.friendlyError(e))));
    }
  }

  /// Doctor: the app reads the values, the doctor checks and approves them.
  Future<void> _readValues() async {
    final NavigatorState nav = Navigator.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    List<Uint8List> pages;
    try {
      pages = await _pages;
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(AuthService.friendlyError(e))));
      return;
    }
    if (!mounted) return;
    final List<LabValue>? values = await nav.push<List<LabValue>>(
      AppRoute<List<LabValue>>(
        builder: (_) => LabEditPage(report: _r, pages: pages),
      ),
    );
    if (values == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await ReportRepository.instance.saveLabValues(_r.id, values);
      if (!mounted) return;
      setState(() {
        _r = _r.withLab(values);
        _resultsTab = true;
        _busy = false;
      });
      messenger.showSnackBar(const SnackBar(
        content: Text('Values approved. Mark the report reviewed so the patient sees them.'),
      ));
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      messenger.showSnackBar(SnackBar(content: Text(AuthService.friendlyError(e))));
    }
  }

  bool get _mine => _r.uploaderUid == AuthService.instance.currentUser?.uid;

  Future<void> _review() async {
    final String? text = await Navigator.of(context).push<String>(
      AppRoute<String>(
        fullscreenDialog: true,
        builder: (_) => ReviewNotePage(
          report: _r,
          suggested: <String>[
            if (_r.hasLabValues) LabSummary.of(_r.labValues, ExplainLang.en),
            if (_r.xrayAi != null && _r.xrayAi!.isChest) _r.xrayAi!.summary(ExplainLang.en),
          ],
        ),
      ),
    );
    if (text == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await ReportRepository.instance.review(_r.id, text);
      if (!mounted) return;
      setState(() {
        _r = _r.reviewedWith(text.trim());
        _busy = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(AuthService.friendlyError(e))));
    }
  }

  /// Copies shared with doctors (for the patient's view).
  List<MedicalReport> get _shares =>
      widget.shares ?? (_r.isPrivate ? <MedicalReport>[] : <MedicalReport>[_r]);

  Future<void> _delete() async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Delete this report?'),
        content: Text(_shares.isEmpty
            ? 'It will be removed from your documents.'
            : 'It will be removed from your documents and from every doctor '
                'you shared it with.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final Map<String, MedicalReport> all = <String, MedicalReport>{_r.id: _r};
      final String? me = AuthService.instance.currentUser?.uid;
      for (final MedicalReport x in _shares) {
        if (x.uploaderUid == me) all[x.id] = x;
      }
      await ReportRepository.instance.deleteAll(all.values);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(AuthService.friendlyError(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    final MedicalReport r = _r;
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: AppBar(
        backgroundColor: AppColors.white,
        surfaceTintColor: AppColors.white,
        title: Text(r.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          if (_mine && !widget.viewOnly)
            IconButton(
              tooltip: 'Delete',
              onPressed: _busy ? null : _delete,
              icon: const Icon(Icons.delete_outline_rounded),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Info
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      [
                        if (widget.asDoctor) r.patientName,
                        if (!widget.asDoctor && !r.isPrivate) withDr(r.doctorName),
                        ReportType.label(r.type),
                        prettyDate(r.reportDate),
                      ].join(' · '),
                      style: t.bodySmall?.copyWith(color: AppColors.inkMuted),
                    ),
                  ),
                  if (!r.isPrivate) ReportStatusPill(report: r),
                ],
              ),
            ),

            if (_showResults)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: SegmentedButton<bool>(
                  showSelectedIcon: false,
                  style: SegmentedButton.styleFrom(
                    selectedBackgroundColor: AppColors.red,
                    selectedForegroundColor: AppColors.onRed,
                    foregroundColor: AppColors.ink,
                    side: const BorderSide(color: AppColors.line),
                  ),
                  segments: const [
                    ButtonSegment<bool>(
                      value: true,
                      icon: Icon(Icons.fact_check_outlined),
                      label: Text('Results'),
                    ),
                    ButtonSegment<bool>(
                      value: false,
                      icon: Icon(Icons.description_outlined),
                      label: Text('Report pages'),
                    ),
                  ],
                  selected: <bool>{_resultsTab},
                  onSelectionChanged: (Set<bool> v) => setState(() => _resultsTab = v.first),
                ),
              ),

            // Results (lab values / X-ray AI) or the pages
            if (_showLab && _resultsTab)
              Expanded(
                child: LabResultsView(
                  values: r.labValues,
                  asDoctor: widget.asDoctor,
                  onEdit: widget.asDoctor && !_busy ? _readValues : null,
                ),
              )
            else if (_showXray && _resultsTab)
              Expanded(
                child: FutureBuilder<List<Uint8List>>(
                  future: _pages,
                  builder: (BuildContext context, AsyncSnapshot<List<Uint8List>> snap) {
                    final List<Uint8List> pg = snap.data ?? const <Uint8List>[];
                    final XrayAiResult x = r.xrayAi!;
                    if (!widget.asDoctor) {
                      return XrayPatientView(
                        result: x,
                        image: x.page < pg.length ? pg[x.page] : null,
                      );
                    }
                    return XrayResultsView(
                      key: ValueKey<String>('xray-${x.page}-${pg.length}-${x.approved}'),
                      result: x,
                      image: x.page < pg.length ? pg[x.page] : null,
                      asDoctor: widget.asDoctor,
                      footer: <Widget>[
                        if (widget.asDoctor) ...[
                          const SizedBox(height: 10),
                          Text(
                            x.outcome != null
                                ? 'Patient will see: "${XrayOutcome.title(x.outcome!, ExplainLang.en)}"'
                                    '${x.sharedKey != null ? ' + the marked area' : ''} (after you mark it reviewed).'
                                : 'Private: the patient sees only your note, not the AI.',
                            style: const TextStyle(fontSize: 12, color: AppColors.inkMuted),
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: _busy ? null : _analyseXray,
                            icon: const Icon(Icons.refresh_rounded),
                            label: const Text('Read again / change what the patient sees'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.red,
                              side: const BorderSide(color: AppColors.red),
                              shape: const StadiumBorder(),
                              minimumSize: const Size.fromHeight(46),
                            ),
                          ),
                        ],
                      ],
                    );
                  },
                ),
              )
            else
            Expanded(
              child: FutureBuilder<List<Uint8List>>(
                future: _pages,
                builder: (BuildContext context, AsyncSnapshot<List<Uint8List>> snap) {
                  if (snap.hasError) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Text(
                          'Could not load the pages.\n${AuthService.friendlyError(snap.error!)}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: AppColors.inkMuted),
                        ),
                      ),
                    );
                  }
                  if (!snap.hasData) {
                    return const Center(
                        child: CircularProgressIndicator(color: AppColors.red));
                  }
                  final List<Uint8List> pages = snap.data!;
                  if (pages.isEmpty) {
                    return const Center(
                      child: Text('No pages.', style: TextStyle(color: AppColors.inkMuted)),
                    );
                  }
                  return Stack(
                    children: [
                      Container(
                        color: const Color(0xFFF4EFEA),
                        child: PageView.builder(
                          itemCount: pages.length,
                          onPageChanged: (int i) => setState(() => _page = i),
                          itemBuilder: (_, int i) => InteractiveViewer(
                            minScale: 1,
                            maxScale: 5,
                            child: Center(
                              child: Image.memory(pages[i], fit: BoxFit.contain),
                            ),
                          ),
                        ),
                      ),
                      if (pages.length > 1)
                        Positioned(
                          bottom: 10,
                          left: 0,
                          right: 0,
                          child: Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 3),
                              decoration: BoxDecoration(
                                color: const Color(0xCC2A1F1D),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                'Page ${_page + 1} of ${pages.length} · swipe',
                                style: const TextStyle(
                                    color: AppColors.white, fontSize: 12),
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),

            // Doctor's note + actions
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
              decoration: const BoxDecoration(
                color: AppColors.surface,
                border: Border(top: BorderSide(color: AppColors.line)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.asDoctor) ...[
                    const _PanelLabel('YOUR NOTE FOR THE PATIENT'),
                    const SizedBox(height: 4),
                    Text(
                      r.doctorNote.isNotEmpty
                          ? r.doctorNote
                          : r.isReviewed
                              ? 'Reviewed. No note added.'
                              : 'Not reviewed yet.',
                      style: t.bodyMedium?.copyWith(color: AppColors.ink),
                    ),
                  ] else if (_shares.isEmpty) ...[
                    const _PanelLabel('SAVED DOCUMENT'),
                    const SizedBox(height: 4),
                    Text(
                      'Only you can see this. Share it with a doctor from '
                      'Saved documents, or from your appointment card on Home.',
                      style: t.bodyMedium?.copyWith(color: AppColors.ink),
                    ),
                  ] else ...[
                    const _PanelLabel('DOCTOR\'S REVIEW'),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 180),
                      child: ListView(
                        shrinkWrap: true,
                        padding: EdgeInsets.zero,
                        children: [
                          for (final MedicalReport x in _shares)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          withDr(x.doctorName),
                                          style: t.bodyMedium?.copyWith(
                                            color: AppColors.ink,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      ReportStatusPill(report: x),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    x.doctorNote.isNotEmpty
                                        ? x.doctorNote
                                        : x.isReviewed
                                            ? 'Reviewed. No note added.'
                                            : 'Waiting for the doctor to review.',
                                    style: t.bodyMedium?.copyWith(color: AppColors.ink),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                  if (widget.asDoctor && r.xrayAi == null && r.canRunXrayAi) ...[
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _analyseXray,
                      icon: const Icon(Icons.auto_awesome_outlined),
                      label: const Text('AI-assisted CXR reading'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.red,
                        side: const BorderSide(color: AppColors.red),
                        backgroundColor: AppColors.white,
                        shape: const StadiumBorder(),
                        minimumSize: const Size.fromHeight(46),
                      ),
                    ),
                  ],
                  if (widget.asDoctor && !r.hasLabValues && r.canReadValues) ...[
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _readValues,
                      icon: const Icon(Icons.auto_awesome_outlined),
                      label: const Text('Extract lab values (AI)'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.red,
                        side: const BorderSide(color: AppColors.red),
                        backgroundColor: AppColors.white,
                        shape: const StadiumBorder(),
                        minimumSize: const Size.fromHeight(46),
                      ),
                    ),
                  ],
                  if (widget.asDoctor) ...[
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      onPressed: _busy ? null : _review,
                      icon: Icon(r.isReviewed
                          ? Icons.edit_note_rounded
                          : Icons.task_alt_rounded),
                      label: Text(r.isReviewed ? 'Edit note' : 'Mark reviewed + add clinical note'),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.red,
                        foregroundColor: AppColors.onRed,
                        shape: const StadiumBorder(),
                        minimumSize: const Size.fromHeight(48),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PanelLabel extends StatelessWidget {
  final String text;

  const _PanelLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: AppColors.inkMuted,
        letterSpacing: 0.6,
      ),
    );
  }
}
