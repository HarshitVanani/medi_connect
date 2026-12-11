import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Lets the doctor drag a square over just the X-ray film (no table, screen
/// edges or fingers) before the AI reads it. Calls [onCrop] with
/// [left, top, width, height] as fractions of the image, or null for
/// "use the whole image".
class XrayCropper extends StatefulWidget {
  final Uint8List image;
  final void Function(List<double>? crop) onCrop;

  const XrayCropper({super.key, required this.image, required this.onCrop});

  @override
  State<XrayCropper> createState() => _XrayCropperState();
}

enum _Drag { none, move, tl, tr, bl, br }

class _XrayCropperState extends State<XrayCropper> {
  ui.Image? _img;
  double _left = 0, _top = 0, _side = 0; // in image pixels
  _Drag _drag = _Drag.none;
  Offset _fixed = Offset.zero; // opposite corner while resizing
  // layout of the displayed image
  double _scale = 1;
  Offset _origin = Offset.zero;

  @override
  void initState() {
    super.initState();
    decodeImageFromList(widget.image).then((ui.Image im) {
      if (!mounted) return;
      final double s = math.min(im.width, im.height) * 0.9;
      setState(() {
        _img = im;
        _side = s;
        _left = (im.width - s) / 2;
        _top = (im.height - s) / 2;
      });
    });
  }

  double get _minSide => math.min(_img!.width, _img!.height) * 0.25;

  Offset _toImage(Offset p) => (p - _origin) / _scale;

  void _start(Offset local) {
    final Offset p = _toImage(local);
    final double grab = 32 / _scale; // finger-sized corner area
    final Map<_Drag, Offset> corners = <_Drag, Offset>{
      _Drag.tl: Offset(_left, _top),
      _Drag.tr: Offset(_left + _side, _top),
      _Drag.bl: Offset(_left, _top + _side),
      _Drag.br: Offset(_left + _side, _top + _side),
    };
    for (final MapEntry<_Drag, Offset> e in corners.entries) {
      if ((p - e.value).distance <= grab) {
        _drag = e.key;
        _fixed = corners[{
          _Drag.tl: _Drag.br, _Drag.tr: _Drag.bl, _Drag.bl: _Drag.tr, _Drag.br: _Drag.tl,
        }[e.key]!]!;
        return;
      }
    }
    final Rect box = Rect.fromLTWH(_left, _top, _side, _side);
    _drag = box.contains(p) ? _Drag.move : _Drag.none;
  }

  void _update(Offset local, Offset delta) {
    final ui.Image im = _img!;
    if (_drag == _Drag.move) {
      setState(() {
        _left = (_left + delta.dx / _scale).clamp(0.0, im.width - _side);
        _top = (_top + delta.dy / _scale).clamp(0.0, im.height - _side);
      });
      return;
    }
    if (_drag == _Drag.none) return;
    final Offset p = _toImage(local);
    final bool right = _drag == _Drag.tr || _drag == _Drag.br; // dragged corner is on the right
    final bool down = _drag == _Drag.bl || _drag == _Drag.br;
    // room available from the fixed corner towards the dragged one
    final double roomX = right ? im.width - _fixed.dx : _fixed.dx;
    final double roomY = down ? im.height - _fixed.dy : _fixed.dy;
    double side = math.max((p.dx - _fixed.dx).abs(), (p.dy - _fixed.dy).abs());
    side = side.clamp(_minSide, math.min(roomX, roomY));
    setState(() {
      _side = side;
      _left = right ? _fixed.dx : _fixed.dx - side;
      _top = down ? _fixed.dy : _fixed.dy - side;
    });
  }

  @override
  Widget build(BuildContext context) {
    final ui.Image? im = _img;
    final TextTheme t = Theme.of(context).textTheme;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
          child: Text(
            'Drag the square over the X-ray film only. Leave out the table, screen edges, '
            'fingers and labels. Drag a corner to resize.',
            style: t.bodySmall?.copyWith(color: AppColors.inkMuted, height: 1.4),
          ),
        ),
        Expanded(
          child: im == null
              ? const Center(child: CircularProgressIndicator(color: AppColors.red))
              : LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints c) {
                    _scale = math.min(c.maxWidth / im.width, c.maxHeight / im.height);
                    final double dw = im.width * _scale, dh = im.height * _scale;
                    _origin = Offset((c.maxWidth - dw) / 2, (c.maxHeight - dh) / 2);
                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onPanStart: (DragStartDetails d) => _start(d.localPosition),
                      onPanUpdate: (DragUpdateDetails d) => _update(d.localPosition, d.delta),
                      onPanEnd: (_) => _drag = _Drag.none,
                      child: CustomPaint(
                        size: Size(c.maxWidth, c.maxHeight),
                        painter: _CropPainter(
                          image: im,
                          origin: _origin,
                          scale: _scale,
                          box: Rect.fromLTWH(_left, _top, _side, _side),
                        ),
                      ),
                    );
                  },
                ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: Column(
            children: [
              FilledButton.icon(
                onPressed: im == null
                    ? null
                    : () => widget.onCrop(<double>[
                          _left / im.width,
                          _top / im.height,
                          _side / im.width,
                          _side / im.height,
                        ]),
                icon: const Icon(Icons.crop_rounded),
                label: const Text('Read this area'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.red,
                  foregroundColor: AppColors.onRed,
                  shape: const StadiumBorder(),
                  minimumSize: const Size.fromHeight(50),
                ),
              ),
              TextButton(
                onPressed: im == null ? null : () => widget.onCrop(null),
                style: TextButton.styleFrom(foregroundColor: AppColors.inkMuted),
                child: const Text('Use the whole image (it is already only the X-ray)'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CropPainter extends CustomPainter {
  final ui.Image image;
  final Offset origin;
  final double scale;
  final Rect box; // image pixels

  _CropPainter({required this.image, required this.origin, required this.scale, required this.box});

  @override
  void paint(Canvas canvas, Size size) {
    final Rect dst = Rect.fromLTWH(origin.dx, origin.dy, image.width * scale, image.height * scale);
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      dst,
      Paint()..filterQuality = FilterQuality.medium,
    );
    final Rect b = Rect.fromLTWH(
        origin.dx + box.left * scale, origin.dy + box.top * scale, box.width * scale, box.height * scale);
    // dim everything outside the square
    final Path outside = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(dst)
      ..addRect(b);
    canvas.drawPath(outside, Paint()..color = const Color(0x99000000));
    // thirds grid + border
    final Paint thin = Paint()
      ..color = const Color(0x66FFFFFF)
      ..strokeWidth = 1;
    for (int i = 1; i < 3; i++) {
      canvas.drawLine(Offset(b.left + b.width * i / 3, b.top), Offset(b.left + b.width * i / 3, b.bottom), thin);
      canvas.drawLine(Offset(b.left, b.top + b.height * i / 3), Offset(b.right, b.top + b.height * i / 3), thin);
    }
    canvas.drawRect(
        b,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Colors.white);
    // corner handles
    final Paint h = Paint()
      ..color = Colors.white
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    const double l = 22;
    for (final Offset c in <Offset>[b.topLeft, b.topRight, b.bottomLeft, b.bottomRight]) {
      final double sx = c.dx == b.left ? 1 : -1, sy = c.dy == b.top ? 1 : -1;
      canvas.drawLine(c, c + Offset(l * sx, 0), h);
      canvas.drawLine(c, c + Offset(0, l * sy), h);
    }
  }

  @override
  bool shouldRepaint(covariant _CropPainter old) =>
      old.box != box || old.scale != scale || old.origin != origin || old.image != image;
}
