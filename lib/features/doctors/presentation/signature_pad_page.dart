import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_background.dart';

/// The doctor signs once with a finger; the signature is printed on every
/// prescription PDF. Returns the signature as a base64 PNG (or null).
class SignaturePadPage extends StatefulWidget {
  const SignaturePadPage({super.key});

  @override
  State<SignaturePadPage> createState() => _SignaturePadPageState();
}

class _SignaturePadPageState extends State<SignaturePadPage> {
  final List<List<Offset>> _strokes = <List<Offset>>[];
  final GlobalKey _boxKey = GlobalKey();
  bool _saving = false;

  Future<void> _save() async {
    if (_strokes.isEmpty) return;
    setState(() => _saving = true);
    try {
      final RenderBox box = _boxKey.currentContext!.findRenderObject()! as RenderBox;
      final Size size = box.size;
      const double scale = 2; // sharper on paper
      final ui.PictureRecorder rec = ui.PictureRecorder();
      final Canvas canvas = Canvas(rec);
      canvas.scale(scale);
      _SignaturePainter(_strokes, ink: const Color(0xFF14213D)).paint(canvas, size);
      final ui.Image img = await rec
          .endRecording()
          .toImage((size.width * scale).round(), (size.height * scale).round());
      final ByteData? data = await img.toByteData(format: ui.ImageByteFormat.png);
      if (data == null || !mounted) return;
      final Uint8List bytes = data.buffer.asUint8List();
      Navigator.of(context).pop(base64Encode(bytes));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IconButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.arrow_back_rounded, color: AppColors.ink),
                ),
                Text('Your signature',
                    style: t.headlineSmall?.copyWith(color: AppColors.ink, fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Text(
                  'Sign inside the box with your finger. It is printed on every prescription PDF.',
                  style: t.bodySmall?.copyWith(color: AppColors.inkMuted),
                ),
                const SizedBox(height: 16),
                AspectRatio(
                  aspectRatio: 3,
                  child: Container(
                    key: _boxKey,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.line, width: 1.5),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: GestureDetector(
                        onPanStart: (DragStartDetails d) =>
                            setState(() => _strokes.add(<Offset>[d.localPosition])),
                        onPanUpdate: (DragUpdateDetails d) =>
                            setState(() => _strokes.last.add(d.localPosition)),
                        child: CustomPaint(
                          painter: _SignaturePainter(_strokes, ink: const Color(0xFF14213D)),
                          size: Size.infinite,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _strokes.isEmpty ? null : () => setState(_strokes.clear),
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Clear'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.ink,
                          side: const BorderSide(color: AppColors.line),
                          shape: const StadiumBorder(),
                          minimumSize: const Size.fromHeight(50),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: (_strokes.isEmpty || _saving) ? null : _save,
                        icon: const Icon(Icons.check_rounded),
                        label: const Text('Use signature'),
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
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SignaturePainter extends CustomPainter {
  final List<List<Offset>> strokes;
  final Color ink;

  _SignaturePainter(this.strokes, {required this.ink});

  @override
  void paint(Canvas canvas, Size size) {
    final Paint p = Paint()
      ..color = ink
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    for (final List<Offset> s in strokes) {
      if (s.length == 1) {
        canvas.drawCircle(s.first, 1.3, p..style = PaintingStyle.fill);
        p.style = PaintingStyle.stroke;
        continue;
      }
      final Path path = Path()..moveTo(s.first.dx, s.first.dy);
      for (int i = 1; i < s.length; i++) {
        path.lineTo(s[i].dx, s[i].dy);
      }
      canvas.drawPath(path, p);
    }
  }

  @override
  bool shouldRepaint(covariant _SignaturePainter old) => true;
}
