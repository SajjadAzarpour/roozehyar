/// Juicy motion kit: entrance animations, press feedback, floating loops,
/// tweened numbers and a lightweight confetti celebration.
/// Pure Flutter + haptics — no packages, no network, offline-safe.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Central haptics helpers so impact feedback is consistent everywhere.
class Motion {
  Motion._();

  static void selection() => HapticFeedback.selectionClick();
  static void light() => HapticFeedback.lightImpact();
  static void medium() => HapticFeedback.mediumImpact();

  /// Two-tap success pattern for achievements (meal logged, fast completed).
  static void success() {
    HapticFeedback.mediumImpact();
    HapticFeedback.selectionClick();
  }

  /// True when the platform asks us to reduce motion.
  static bool reduced(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context);
}

/// Fade + slide-up entrance that plays once when the widget first mounts.
/// Use `index` to stagger siblings.
class FadeSlideIn extends StatefulWidget {
  const FadeSlideIn(
      {super.key,
      required this.child,
      this.index = 0,
      this.dy = 18,
      this.dx = 0,
      this.duration = const Duration(milliseconds: 420)});
  final Widget child;
  final int index;
  final double dy;
  final double dx;
  final Duration duration;

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn> {
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _shown = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (Motion.reduced(context)) return widget.child;
    return AnimatedSlide(
      offset: Offset(
          _shown ? 0 : widget.dx / 400, _shown ? 0 : widget.dy / 400),
      duration: widget.duration + Duration(milliseconds: 60 * widget.index),
      curve: Curves.easeOutCubic,
      child: AnimatedOpacity(
        opacity: _shown ? 1 : 0,
        duration: widget.duration,
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// Wraps any tappable widget with a springy scale-down on press.
class PressScale extends StatefulWidget {
  const PressScale(
      {super.key,
      required this.child,
      this.onTap,
      this.onLongPress,
      this.scale = 0.955});
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        duration: Duration(milliseconds: _down ? 90 : 170),
        curve: _down ? Curves.easeOut : Curves.easeOutBack,
        child: widget.child,
      ),
    );
  }
}

/// Gentle infinite vertical bob — for hero images and empty states.
class Floaty extends StatefulWidget {
  const Floaty(
      {super.key,
      required this.child,
      this.amplitude = 4,
      this.period = const Duration(milliseconds: 2600)});
  final Widget child;
  final double amplitude;
  final Duration period;

  @override
  State<Floaty> createState() => _FloatyState();
}

class _FloatyState extends State<Floaty> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: widget.period)
        ..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (Motion.reduced(context)) return widget.child;
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) => Transform.translate(
        offset: Offset(0, math.sin(_c.value * math.pi) * -widget.amplitude),
        child: child,
      ),
      child: widget.child,
    );
  }
}

/// Tween-animated numeric text; counts up from 0 on mount and eases between
/// subsequent values. `builder` receives the animated double.
class AnimatedNumberText extends StatelessWidget {
  const AnimatedNumberText(
      {super.key,
      required this.value,
      required this.builder,
      this.duration = const Duration(milliseconds: 750)});
  final double value;
  final Widget Function(BuildContext context, double value) builder;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    if (Motion.reduced(context)) return builder(context, value);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => builder(context, v),
    );
  }
}

/// Implicitly tween any double in 0..1 (used for bar ratios, arcs, …).
class TweenedDouble extends StatelessWidget {
  const TweenedDouble(
      {super.key,
      required this.value,
      required this.builder,
      this.duration = const Duration(milliseconds: 600)});
  final double value;
  final Widget Function(BuildContext context, double value, Widget? child)
      builder;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    if (Motion.reduced(context)) return builder(context, value.clamp(0.0, 1.0), null);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.clamp(0.0, 1.0)),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: builder,
    );
  }
}

/// Confetti celebration — a short particle burst over the whole app.
class Celebration {
  Celebration._();

  /// Drops colorful petals from the top of the screen. Fire-and-forget;
  /// the overlay removes itself when done. Also triggers success haptics.
  static void burst(BuildContext context,
      {int count = 90, List<Color>? colors, Duration lifetime = const Duration(milliseconds: 1700)}) {
    Motion.success();
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => IgnorePointer(
        child: _ConfettiLayer(
          count: count,
          lifetime: lifetime,
          colors: colors ??
              const [
                Color(0xFF0E5B4F),
                Color(0xFF147D6E),
                Color(0xFFB8860B),
                Color(0xFFE4C666),
                Color(0xFF1D4E89),
                Color(0xFFC0392B),
              ],
          onDone: () => entry.remove(),
        ),
      ),
    );
    overlay.insert(entry);
  }
}

class _Particle {
  _Particle(math.Random r, List<Color> colors)
      : x = r.nextDouble(),
        size = 5 + r.nextDouble() * 7,
        color = colors[r.nextInt(colors.length)],
        fall = 620 + r.nextDouble() * 780,
        drift = (r.nextDouble() - 0.5) * 260,
        spin = (r.nextDouble() - 0.5) * 14,
        delay = r.nextDouble() * 0.18,
        round = r.nextBool();
  final double x, size, fall, drift, spin, delay;
  final Color color;
  final bool round;
}

class _ConfettiLayer extends StatefulWidget {
  const _ConfettiLayer(
      {required this.count,
      required this.colors,
      required this.lifetime,
      required this.onDone});
  final int count;
  final List<Color> colors;
  final Duration lifetime;
  final VoidCallback onDone;

  @override
  State<_ConfettiLayer> createState() => _ConfettiLayerState();
}

class _ConfettiLayerState extends State<_ConfettiLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: widget.lifetime)
        ..forward().whenComplete(widget.onDone);
  late final List<_Particle> _parts = () {
    final r = math.Random();
    return [for (var i = 0; i < widget.count; i++) _Particle(r, widget.colors)];
  }();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (Motion.reduced(context)) {
      return const SizedBox.shrink();
    }
    return CustomPaint(
      size: Size.infinite,
      painter: _ConfettiPainter(t: _c, parts: _parts),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter({required this.t, required this.parts})
      : super(repaint: t);
  final Animation<double> t;
  final List<_Particle> parts;

  @override
  void paint(Canvas canvas, Size size) {
    final time = t.value;
    final fade = time > 0.75 ? ((1 - time) / 0.25).clamp(0.0, 1.0) : 1.0;
    for (final p in parts) {
      final local = (time - p.delay) / (1 - p.delay);
      if (local <= 0) continue;
      final eased = Curves.easeInQuad.transform(local);
      final y = -40 + eased * p.fall * (size.height / 700).clamp(0.7, 1.4);
      if (y > size.height + 30) continue;
      final x = p.x * size.width + local * p.drift;
      final angle = local * p.spin;
      final wobble = math.sin(local * 18) * 0.5;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(angle + wobble);
      final paint = Paint()
        ..color = p.color.withValues(alpha: fade)
        ..style = PaintingStyle.fill;
      final r = Radius.circular(p.round ? p.size / 2 : 2);
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromCenter(
                  center: Offset.zero, width: p.size, height: p.size * 0.62),
              r),
          paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => false;
}
