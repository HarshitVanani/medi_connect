import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Animated gradient background used on every screen.
/// Slow drifting glows, a gentle "breathing" coral light, and the coral
/// glow softly follows your finger when you touch or scroll.
class HeroBackground extends StatefulWidget {
  final Widget child;

  const HeroBackground({super.key, required this.child});

  @override
  State<HeroBackground> createState() => _HeroBackgroundState();
}

class _HeroBackgroundState extends State<HeroBackground>
    with SingleTickerProviderStateMixin {
  // --- Tweak these ---------------------------------------------------------
  static const int _coralStrength = 0xB3; // 0x00 (off) .. 0xFF (strongest)
  static const double _touchFollow = 0.35; // how far the glow follows a finger
  static const int _driftSeconds = 24; // bigger number = slower movement
  // -------------------------------------------------------------------------

  late final AnimationController _controller;
  Alignment _target = Alignment.center;
  Alignment _current = Alignment.center;
  Size _size = Size.zero;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: _driftSeconds),
    )..repeat();
    // Smoothly chase the finger position every frame.
    _controller.addListener(() {
      _current = Alignment.lerp(_current, _target, 0.06)!;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Respect the phone's "remove animations" accessibility setting.
    final bool reduceMotion = MediaQuery.of(context).disableAnimations;
    if (reduceMotion) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onPointer(PointerEvent e) {
    if (_size.width <= 0 || _size.height <= 0) return;
    _target = Alignment(
      (e.localPosition.dx / _size.width) * 2 - 1,
      (e.localPosition.dy / _size.height) * 2 - 1,
    );
  }

  void _resetPointer(PointerEvent e) {
    _target = Alignment.center;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        _size = constraints.biggest;
        return Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: _onPointer,
          onPointerMove: _onPointer,
          onPointerUp: _resetPointer,
          onPointerCancel: _resetPointer,
          child: Stack(
            children: [
              // Only the glow layer repaints every frame, not the screen content.
              Positioned.fill(
                child: RepaintBoundary(
                  child: AnimatedBuilder(
                    animation: _controller,
                    builder: (BuildContext context, Widget? _) => _glows(),
                  ),
                ),
              ),
              Positioned.fill(child: widget.child),
            ],
          ),
        );
      },
    );
  }

  Widget _glows() {
    final double a = _controller.value * 2 * math.pi;
    final double s = math.sin(a);
    final double c = math.cos(a);

    return Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [AppColors.navy, AppColors.navyDeep],
            ),
          ),
        ),
        // Cool blue-grey glow on the left.
        _glow(
          Alignment(-0.9 + 0.25 * c, -0.3 + 0.2 * s),
          0.9,
          const Color(0x668A9BB8),
        ),
        // Main coral glow: drifts, breathes, and follows your finger.
        _glow(
          Alignment(
            0.35 + 0.30 * s + _current.x * _touchFollow,
            -0.25 + 0.20 * c + _current.y * (_touchFollow * 0.7),
          ),
          0.8 + 0.08 * math.sin(2 * a),
          AppColors.coral.withAlpha(_coralStrength),
        ),
        // Soft coral warmth near the bottom for depth.
        _glow(
          Alignment(0.9 - 0.25 * s, 0.85 - 0.15 * c),
          0.7,
          AppColors.coral.withAlpha(0x40),
        ),
      ],
    );
  }

  Widget _glow(Alignment center, double radius, Color color) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: center,
          radius: radius,
          colors: [color, color.withAlpha(0)],
        ),
      ),
    );
  }
}
