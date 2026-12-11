import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;

import '../../core/theme/app_colors.dart';
import '../explainer/explain_lang.dart';
import 'xray_ai.dart';
import 'xray_result.dart';

Color xrayBandColor(String band) {
  switch (band) {
    case XrayBand.likely:
      return AppColors.red;
    case XrayBand.unsure:
      return const Color(0xFFB7791F);
    default:
      return AppColors.success;
  }
}

/// Smooth heatmap as a small PNG (112 × 112), drawn stretched over the X-ray.
/// Only areas with MORE evidence than the image's average are coloured, and
/// the colour is fainter when the AI is unsure.
final Map<String, Uint8List> _heatCache = <String, Uint8List>{};

Uint8List heatmapPng(List<double> cam, double strength) {
  final String key = '${cam.hashCode}-$strength';
  final Uint8List? hit = _heatCache[key];
  if (hit != null) return hit;
  final double mean = cam.reduce((double a, double b) => a + b) / cam.length;
  final double mx = cam.reduce(math.max);
  final double span = (mx - mean) <= 1e-9 ? 1 : mx - mean;
  double at(double y, double x) {
    final double fy = (y * 7 - 0.5).clamp(0.0, 6.0), fx = (x * 7 - 0.5).clamp(0.0, 6.0);
    final int y0 = fy.floor(), x0 = fx.floor();
    final int y1 = math.min(y0 + 1, 6), x1 = math.min(x0 + 1, 6);
    final double ty = fy - y0, tx = fx - x0;
    double v(int yy, int xx) => ((cam[yy * 7 + xx] - mean) / span).clamp(0.0, 1.0);
    return v(y0, x0) * (1 - ty) * (1 - tx) + v(y0, x1) * (1 - ty) * tx +
        v(y1, x0) * ty * (1 - tx) + v(y1, x1) * ty * tx;
  }

  const int n = 112;
  final img.Image out = img.Image(width: n, height: n, numChannels: 4);
  for (int y = 0; y < n; y++) {
    for (int x = 0; x < n; x++) {
      final double v = at((y + 0.5) / n, (x + 0.5) / n);
      if (v < 0.2) {
        out.setPixelRgba(x, y, 0, 0, 0, 0);
        continue;
      }
      // yellow → orange → red as evidence grows
      final int r = 255;
      final int g = (230 * (1 - v)).round().clamp(0, 255);
      final int a = (255 * strength * (0.25 + 0.5 * v)).round().clamp(0, 255);
      out.setPixelRgba(x, y, r, g, 40, a);
    }
  }
  final Uint8List png = img.encodePng(out);
  if (_heatCache.length > 40) _heatCache.clear();
  _heatCache[key] = png;
  return png;
}

/// The X-ray (centre square, like the model saw it) with an optional heatmap.
class XrayHeatmapImage extends StatelessWidget {
  final Uint8List image;
  final List<double>? cam; // 7 × 7, null = no overlay
  final double strength; // 1 = Likely, fainter when unsure

  const XrayHeatmapImage({super.key, required this.image, this.cam, this.strength = 1});

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Container(color: Colors.black),
            Image.memory(image, fit: BoxFit.cover, gaplessPlayback: true),
            if (cam != null && cam!.length == 49)
              IgnorePointer(
                child: Image.memory(
                  heatmapPng(cam!, strength),
                  fit: BoxFit.fill,
                  filterQuality: FilterQuality.medium,
                  gaplessPlayback: true,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

Color outcomeColor(String o) => o == XrayOutcome.normal
    ? AppColors.success
    : o == XrayOutcome.discuss
        ? const Color(0xFFB7791F)
        : AppColors.danger;

IconData outcomeIcon(String o) => o == XrayOutcome.normal
    ? Icons.check_circle_rounded
    : o == XrayOutcome.discuss
        ? Icons.chat_bubble_rounded
        : Icons.priority_high_rounded;

/// What the PATIENT sees: one coloured card with the doctor's decision, and
/// (only if the doctor chose to share it) the area the doctor marked.
class XrayPatientView extends StatefulWidget {
  final XrayAiResult result;
  final Uint8List? image; // the whole page (cropped here if needed)

  const XrayPatientView({super.key, required this.result, required this.image});

  @override
  State<XrayPatientView> createState() => _XrayPatientViewState();
}

class _XrayPatientViewState extends State<XrayPatientView> {
  static ExplainLang _last = ExplainLang.en;
  ExplainLang _lang = _last;
  late Future<Uint8List?> _img = _prepare();

  Future<Uint8List?> _prepare() async {
    final Uint8List? src = widget.image;
    if (src == null || widget.result.sharedKey == null) return null;
    final List<double>? crop = widget.result.crop;
    return crop == null ? src : cropXray(src, crop);
  }

  @override
  void didUpdateWidget(covariant XrayPatientView old) {
    super.didUpdateWidget(old);
    if (old.image != widget.image || old.result != widget.result) _img = _prepare();
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    final String o = widget.result.outcome ?? XrayOutcome.discuss;
    final Color c = outcomeColor(o);
    final XrayFinding? shared = widget.result.finding(widget.result.sharedKey);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
      children: [
        Wrap(
          spacing: 8,
          children: [
            for (final ExplainLang x in ExplainLang.values)
              ChoiceChip(
                label: Text(x.label),
                selected: _lang == x,
                showCheckmark: false,
                selectedColor: AppColors.red,
                backgroundColor: AppColors.white,
                side: BorderSide(color: _lang == x ? AppColors.red : AppColors.line),
                labelStyle: TextStyle(
                  color: _lang == x ? AppColors.onRed : AppColors.ink,
                  fontWeight: FontWeight.w600,
                ),
                onSelected: (_) => setState(() => _lang = _last = x),
              ),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(22)),
          child: Row(
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: AppColors.white.withValues(alpha: 0.25),
                child: Icon(outcomeIcon(o), color: AppColors.white, size: 30),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      XrayOutcome.title(o, _lang),
                      style: t.titleLarge?.copyWith(color: AppColors.white, fontWeight: FontWeight.w700, height: 1.2),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      XrayOutcome.subtitle(o, _lang),
                      style: t.bodyMedium?.copyWith(color: AppColors.white, height: 1.35),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (shared != null && shared.cam.length == 49) ...[
          const SizedBox(height: 16),
          Text(XrayOutcome.markedArea.of(_lang),
              style: t.titleSmall?.copyWith(color: AppColors.ink, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          FutureBuilder<Uint8List?>(
            future: _img,
            builder: (BuildContext context, AsyncSnapshot<Uint8List?> snap) => snap.data == null
                ? const SizedBox(height: 40)
                : XrayHeatmapImage(image: snap.data!, cam: shared.cam, strength: 0.8),
          ),
        ],
        const SizedBox(height: 14),
        Row(
          children: [
            const Icon(Icons.verified_user_outlined, size: 16, color: AppColors.inkMuted),
            const SizedBox(width: 6),
            Expanded(
              child: Text(XrayOutcome.checkedBy.of(_lang),
                  style: t.bodySmall?.copyWith(color: AppColors.inkMuted)),
            ),
          ],
        ),
      ],
    );
  }
}

/// Band chip: Likely / AI unsure / Unlikely.
class XrayBandChip extends StatelessWidget {
  final String band;
  final ExplainLang lang;

  const XrayBandChip({super.key, required this.band, this.lang = ExplainLang.en});

  @override
  Widget build(BuildContext context) {
    final Color c = xrayBandColor(band);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
      child: Text(
        XrayBand.label(band, lang).toUpperCase(),
        style: TextStyle(color: c, fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 0.4),
      ),
    );
  }
}

/// The reading: image + heatmap on top, then every finding (tap one to see
/// where the AI looked). Used by the doctor (with %) and the patient.
class XrayResultsView extends StatefulWidget {
  final XrayAiResult result;
  final Uint8List? image; // the page the AI read
  final bool imageIsCropped; // true: [image] is already the square the AI read
  final bool asDoctor;
  final List<Widget> footer;
  final ValueChanged<String?>? onSelected; // which finding's heatmap is showing

  const XrayResultsView({
    super.key,
    required this.result,
    required this.image,
    this.imageIsCropped = false,
    required this.asDoctor,
    this.footer = const <Widget>[],
    this.onSelected,
  });

  @override
  State<XrayResultsView> createState() => _XrayResultsViewState();
}

class _XrayResultsViewState extends State<XrayResultsView> {
  static ExplainLang _last = ExplainLang.en;
  ExplainLang _lang = _last;
  String? _selected;
  bool _showUnsure = false;
  bool _showUnlikely = false;
  Future<Uint8List?>? _shown; // the square the AI read (cropped from the page if needed)

  Future<Uint8List?> _prepareImage() async {
    final Uint8List? src = widget.image;
    final List<double>? crop = widget.result.crop;
    if (src == null) return null;
    if (widget.imageIsCropped || crop == null) return src;
    return cropXray(src, crop);
  }

  @override
  void didUpdateWidget(covariant XrayResultsView old) {
    super.didUpdateWidget(old);
    if (old.image != widget.image || old.result.crop != widget.result.crop) {
      _shown = _prepareImage();
    }
  }

  @override
  void initState() {
    super.initState();
    final List<XrayFinding> d = widget.result.details;
    if (d.isNotEmpty && d.first.band == XrayBand.likely) _selected = d.first.key;
    _shown = _prepareImage();
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    final XrayAiResult r = widget.result;
    final ExplainLang l = widget.asDoctor ? ExplainLang.en : _lang;
    XrayFinding? sel;
    for (final XrayFinding f in r.findings) {
      if (f.key == _selected) sel = f;
    }

    final XrayFinding? selFinal = sel; // a final copy, safe to use inside closures
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
      children: [
        if (!widget.asDoctor) ...[
          Wrap(
            spacing: 8,
            children: [
              for (final ExplainLang x in ExplainLang.values)
                ChoiceChip(
                  label: Text(x.label),
                  selected: _lang == x,
                  showCheckmark: false,
                  selectedColor: AppColors.red,
                  backgroundColor: AppColors.white,
                  side: BorderSide(color: _lang == x ? AppColors.red : AppColors.line),
                  labelStyle: TextStyle(
                    color: _lang == x ? AppColors.onRed : AppColors.ink,
                    fontWeight: FontWeight.w600,
                  ),
                  onSelected: (_) => setState(() => _lang = _last = x),
                ),
            ],
          ),
          const SizedBox(height: 10),
        ],
        if (!r.isChest)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: AppColors.creamDeep, borderRadius: BorderRadius.circular(14)),
            child: Text(
              r.verdict == 'uncertain'
                  ? 'The AI is not sure this is a chest X-ray (${(r.pChest * 100).round()}%), so it did not read it. '
                      'Try a clearer, straight photo of the whole chest film.'
                  : r.verdict == 'other_xray'
                      ? 'This looks like an X-ray of another body part. AI reading is only available for chest X-rays.'
                      : XrayText.notChest.of(l),
              style: t.bodyMedium?.copyWith(color: AppColors.ink, height: 1.4),
            ),
          )
        else ...[
          if (widget.image != null) ...[
            FutureBuilder<Uint8List?>(
              future: _shown,
              builder: (BuildContext context, AsyncSnapshot<Uint8List?> snap) => snap.data == null
                  ? const AspectRatio(
                      aspectRatio: 1,
                      child: Center(child: CircularProgressIndicator(color: AppColors.red)),
                    )
                  : XrayHeatmapImage(
              image: snap.data!,
              cam: selFinal == null || selFinal.band == XrayBand.unlikely ? null : selFinal.cam,
              strength: selFinal?.band == XrayBand.likely ? 1.0 : 0.6,
            ),
            ),
            const SizedBox(height: 6),
            Text(
              sel == null
                  ? 'Tap a finding to see where the AI looked.'
                  : sel.band == XrayBand.unlikely
                      ? 'No heatmap: the AI found no clear signs of "${XrayText.name(sel.key, l)}".'
                      : 'Coloured area: where the AI saw the most signs of "${XrayText.name(sel.key, l)}"'
                          '${sel.band == XrayBand.unsure ? ' (it is unsure, so treat this as a hint)' : ''}.',
              style: t.bodySmall?.copyWith(color: AppColors.inkMuted),
            ),
            const SizedBox(height: 12),
          ],
          if (widget.asDoctor) _suggestion(r, t),
          if (r.overall != null) _overall(r.overall!, l, t),
          const SizedBox(height: 10),
          ..._group(r, XrayBand.likely, l, t, open: true, onToggle: null),
          ..._group(r, XrayBand.unsure, l, t, open: _showUnsure,
              onToggle: () => setState(() => _showUnsure = !_showUnsure)),
          ..._group(r, XrayBand.unlikely, l, t, open: _showUnlikely,
              onToggle: () => setState(() => _showUnlikely = !_showUnlikely)),
          const SizedBox(height: 8),
          Text(
            widget.asDoctor
                ? 'AI suggestion for you, not a diagnosis. "Likely" means please check: for rare findings it '
                    'is right only about 1 time in 3-5. "Unlikely" was right 98-99.8% of the time in testing.'
                : XrayText.disclaimer.of(l),
            style: t.bodySmall?.copyWith(color: AppColors.inkMuted, height: 1.35),
          ),
        ],
        ...widget.footer,
      ],
    );
  }

  /// One band's findings: a header (tap to open/close) and its rows.
  List<Widget> _group(XrayAiResult r, String band, ExplainLang l, TextTheme t,
      {required bool open, required VoidCallback? onToggle}) {
    final List<XrayFinding> items = r.details.where((XrayFinding f) => f.band == band).toList();
    if (items.isEmpty) return const <Widget>[];
    final Color c = xrayBandColor(band);
    final String title = band == XrayBand.likely
        ? '${XrayBand.label(band, l)} (${items.length})'
        : band == XrayBand.unsure
            ? '${XrayBand.label(band, l)}: ${widget.asDoctor ? 'your call' : 'doctor checks'} (${items.length})'
            : '${XrayText.noSignsOf.of(l)} (${items.length})';
    return <Widget>[
      InkWell(
        onTap: onToggle,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(2, 10, 2, 8),
          child: Row(
            children: [
              Container(width: 10, height: 10, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(title,
                    style: t.titleSmall?.copyWith(color: AppColors.ink, fontWeight: FontWeight.w700)),
              ),
              if (onToggle != null)
                Icon(open ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: AppColors.inkMuted),
            ],
          ),
        ),
      ),
      if (open)
        for (final XrayFinding f in items) _row(f, l, t)
      else
        Padding(
          padding: const EdgeInsets.only(left: 20, bottom: 6),
          child: Text(
            items.map((XrayFinding f) => XrayText.name(f.key, l)).join(' · '),
            style: t.bodySmall?.copyWith(color: AppColors.inkMuted),
          ),
        ),
    ];
  }

  Widget _suggestion(XrayAiResult r, TextTheme t) {
    final ({String outcome, String reason}) s = XrayOutcome.suggest(r);
    final Color c = outcomeColor(s.outcome);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(16)),
      child: Row(
        children: [
          Icon(outcomeIcon(s.outcome), color: AppColors.white),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(
              TextSpan(children: <InlineSpan>[
                TextSpan(
                  text: 'AI suggests: ${XrayOutcome.doctorLabel(s.outcome)}\n',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
                TextSpan(text: s.reason[0].toUpperCase() + s.reason.substring(1)),
              ]),
              style: t.bodyMedium?.copyWith(color: AppColors.white, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }

  Widget _overall(XrayFinding f, ExplainLang l, TextTheme t) {
    final Color c = xrayBandColor(f.band);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(
            f.band == XrayBand.likely
                ? Icons.info_outline_rounded
                : f.band == XrayBand.unsure
                    ? Icons.help_outline_rounded
                    : Icons.verified_outlined,
            color: c,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '${XrayText.name('abnormal', l)}: ${XrayBand.label(f.band, l)}'
              '${widget.asDoctor ? '  (${(f.p * 100).toStringAsFixed(1)}%)' : ''}',
              style: t.bodyMedium?.copyWith(color: AppColors.ink, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(XrayFinding f, ExplainLang l, TextTheme t) {
    final Color c = xrayBandColor(f.band);
    final bool on = _selected == f.key;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: on ? c.withValues(alpha: 0.08) : AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            setState(() => _selected = on ? null : f.key);
            widget.onSelected?.call(_selected);
          },
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border(left: BorderSide(color: c, width: 4)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        XrayText.name(f.key, l),
                        style: t.bodyMedium?.copyWith(color: AppColors.ink, fontWeight: FontWeight.w700),
                      ),
                    ),
                    if (widget.asDoctor)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Text('${(f.p * 100).toStringAsFixed(1)}%',
                            style: TextStyle(color: c, fontWeight: FontWeight.w700, fontSize: 12.5)),
                      ),
                    XrayBandChip(band: f.band, lang: l),
                    const SizedBox(width: 4),
                    Icon(on ? Icons.visibility_rounded : Icons.visibility_outlined,
                        size: 18, color: on ? c : AppColors.inkMuted),
                  ],
                ),
                if (f.experimental)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      XrayText.experimentalTb.of(l),
                      style: const TextStyle(fontSize: 11.5, color: AppColors.inkMuted, fontStyle: FontStyle.italic),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
