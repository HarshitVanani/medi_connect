import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/app_colors.dart';

/// Opening animation. Starts exactly where the native splash leaves off
/// (red screen, white cross in the middle), so the hand-over is seamless:
///   1. the heartbeat line draws itself across the cross,
///   2. the cross gives one soft "beat",
///   3. the name and tagline rise in,
///   4. everything cross-fades into [next].
/// It runs while [start] (Firebase start-up) completes: the app appears when
/// BOTH the animation and [start] are done. If start-up fails, "Try again".
class SplashIntro extends StatefulWidget {
  final Future<void> Function() start;
  final Widget Function() next;

  const SplashIntro({super.key, required this.start, required this.next});

  @override
  State<SplashIntro> createState() => _SplashIntroState();
}

class _SplashIntroState extends State<SplashIntro> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1700));
  bool _done = false;
  bool _started = false;
  Object? _error;

  Future<void> _run() async {
    if (_error != null) setState(() => _error = null);
    try {
      await Future.wait<void>(<Future<void>>[
        widget.start(),
        _c.forward(from: _c.value).orCancel.catchError((Object _) {}),
      ]);
      if (mounted) setState(() => _done = true);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Accessibility: "Remove animations" → a short, still splash.
    if (MediaQuery.of(context).disableAnimations) {
      _c.duration = const Duration(milliseconds: 300);
    }
    if (!_started) {
      _started = true;
      _run();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 450),
      switchInCurve: Curves.easeOut,
      child: _done ? KeyedSubtree(key: const ValueKey<String>('app'), child: widget.next()) : _intro(),
    );
  }

  Widget _intro() {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      key: const ValueKey<String>('intro'),
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: AppColors.red,
        body: AnimatedBuilder(
          animation: _c,
          builder: (BuildContext context, _) {
            final double t = _c.value;
            final double line = Curves.easeInOut.transform(_seg(t, 0.05, 0.50));
            // One soft heartbeat right after the line finishes.
            final double beat = math.sin(math.pi * _seg(t, 0.45, 0.68));
            final double text = Curves.easeOutCubic.transform(_seg(t, 0.55, 0.90));
            // Fill the whole screen (the Scaffold body would otherwise shrink
            // the Stack to the 288-dp cross and pin it to the top-left).
            return Stack(
              fit: StackFit.expand,
              alignment: Alignment.center,
              children: <Widget>[
                // Same size & position as the native splash icon (288 dp box).
                Center(
                  child: Transform.scale(
                    scale: 1 + 0.07 * beat,
                    child: CustomPaint(size: const Size.square(288), painter: _CrossPainter(line)),
                  ),
                ),
                Positioned.fill(
                  child: Align(
                    alignment: const Alignment(0, 0.42),
                    child: Opacity(
                      opacity: text,
                      child: Transform.translate(
                        offset: Offset(0, 18 * (1 - text)),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text('MediConnect',
                                style: GoogleFonts.poppins(
                                    color: AppColors.onRed, fontSize: 32, fontWeight: FontWeight.w700)),
                            const SizedBox(height: 4),
                            Text('Book your doctor. Skip the waiting room.',
                                style: GoogleFonts.poppins(
                                    color: AppColors.onRed.withValues(alpha: 0.88), fontSize: 14)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (_error != null)
                  Positioned(
                    left: 24,
                    right: 24,
                    bottom: 48,
                    child: Column(
                      children: <Widget>[
                        Text('Could not start. Check your internet connection.',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.poppins(color: AppColors.onRed)),
                        const SizedBox(height: 8),
                        OutlinedButton(
                          onPressed: _run,
                          style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.onRed,
                              side: const BorderSide(color: AppColors.onRed)),
                          child: const Text('Try again'),
                        ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  /// Maps t ∈ [a, b] to 0…1 (clamped).
  static double _seg(double t, double a, double b) => ((t - a) / (b - a)).clamp(0.0, 1.0);
}

/// The app-icon glyph: white rounded cross + red heartbeat line drawn up to [line].
/// Proportions match assets/icon/icon_foreground.png exactly.
class _CrossPainter extends CustomPainter {
  final double line;

  _CrossPainter(this.line);

  @override
  void paint(Canvas canvas, Size size) {
    final double s = size.width;
    final Offset c = Offset(s / 2, s / 2);
    final double arm = s * 0.39, th = s * 0.1482, r = th * 0.32;
    final Paint white = Paint()..color = AppColors.onRed;
    canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: c, width: th, height: arm), Radius.circular(r)), white);
    canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: c, width: arm, height: th), Radius.circular(r)), white);
    if (line <= 0) return;

    const List<Offset> pts = <Offset>[
      Offset(-0.5, 0), Offset(-0.2, 0), Offset(-0.1, -0.16), Offset(0.02, 0.18),
      Offset(0.12, -0.07), Offset(0.2, 0), Offset(0.5, 0),
    ];
    final double w = arm * 0.86;
    final Path path = Path();
    for (int i = 0; i < pts.length; i++) {
      final Offset p = Offset(c.dx + pts[i].dx * w, c.dy + pts[i].dy * th * 1.6);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    final Path drawn = Path();
    for (final metric in path.computeMetrics()) {
      drawn.addPath(metric.extractPath(0, metric.length * line), Offset.zero);
    }
    canvas.drawPath(
      drawn,
      Paint()
        ..color = AppColors.red
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.028 * 0.78
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_CrossPainter old) => old.line != line;
}
