/// Juicy motion kit: entrance animations, press feedback, floating loops,
/// tweened numbers and a lightweight confetti celebration.
/// Pure Flutter + haptics — no packages, no network, offline-safe.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_sounds.dart';

/// Central haptics helpers so impact feedback is consistent everywhere.
class Motion {
  Motion._();

  static void selection() {
    HapticFeedback.selectionClick();
    unawaited(AppSounds.instance.play(UiSound.selection));
  }

  static void light() {
    HapticFeedback.lightImpact();
    unawaited(AppSounds.instance.play(UiSound.selection));
  }

  static void medium() {
    HapticFeedback.mediumImpact();
    unawaited(AppSounds.instance.play(UiSound.selection));
  }

  static void water() {
    HapticFeedback.lightImpact();
    unawaited(AppSounds.instance.play(UiSound.water));
  }

  static void _gentle(UiSound sound) {
    HapticFeedback.selectionClick();
    unawaited(AppSounds.instance.play(sound));
  }

  static void navigate() => _gentle(UiSound.navigation);
  static void reveal() => _gentle(UiSound.reveal);
  static void dismiss() => _gentle(UiSound.dismiss);
  static void toggle(bool enabled) =>
      _gentle(enabled ? UiSound.toggleOn : UiSound.toggleOff);
  static void favorite() => _gentle(UiSound.favorite);
  static void undo() => _gentle(UiSound.undo);
  static void capture() => _gentle(UiSound.capture);
  static void fastingStart() => _gentle(UiSound.fastingStart);
  static void fastingComplete() => _gentle(UiSound.fastingComplete);

  /// Two-tap success pattern for achievements (meal logged, fast completed).
  static void success({bool sound = true}) {
    HapticFeedback.mediumImpact();
    HapticFeedback.selectionClick();
    if (sound) unawaited(AppSounds.instance.play(UiSound.success));
  }

  /// True when the platform asks us to reduce motion.
  static bool reduced(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context);
}

/// Fade + slide-up entrance that plays once when the widget first mounts.
/// Use `index` to stagger siblings.
class FadeSlideIn extends StatefulWidget {
  const FadeSlideIn({
    super.key,
    required this.child,
    this.index = 0,
    this.dy = 18,
    this.dx = 0,
    this.duration = const Duration(milliseconds: 420),
  });
  final Widget child;
  final int index;
  final double dy;
  final double dx;
  final Duration duration;

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _entrance;
  Timer? _delay;
  bool _scheduled = false;
  bool _reduced = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    _entrance = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = Motion.reduced(context);
    if (_reduced) {
      _delay?.cancel();
      _controller.value = 1;
      return;
    }
    if (_scheduled || _controller.isCompleted) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _reduced) return;
      // Stagger the start, keeping every card's motion equally quick.
      _delay = Timer(
        Duration(milliseconds: 60 * math.max(0, widget.index)),
        () {
          if (mounted && !_reduced) _controller.forward();
        },
      );
    });
  }

  @override
  void didUpdateWidget(covariant FadeSlideIn oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _controller.duration = widget.duration;
    }
  }

  @override
  void dispose() {
    _delay?.cancel();
    _entrance.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_reduced) return widget.child;
    return AnimatedBuilder(
      animation: _entrance,
      builder: (_, child) => Transform.translate(
        offset: Offset(
          widget.dx * (1 - _entrance.value),
          widget.dy * (1 - _entrance.value),
        ),
        child: IgnorePointer(ignoring: _controller.value == 0, child: child),
      ),
      child: FadeTransition(
        opacity: _entrance,
        alwaysIncludeSemantics: true,
        child: widget.child,
      ),
    );
  }
}

/// Wraps any tappable widget with a springy scale-down on press.
class PressScale extends StatefulWidget {
  const PressScale({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.scale = 0.955,
  });
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;
  bool _focused = false;
  Timer? _keyboardRelease;

  bool get _enabled => widget.onTap != null || widget.onLongPress != null;

  void _setDown(bool value) {
    if (_down == value) return;
    setState(() => _down = value);
  }

  void _activate() {
    if (widget.onTap == null) return;
    _keyboardRelease?.cancel();
    if (!Motion.reduced(context)) {
      _setDown(true);
      _keyboardRelease = Timer(const Duration(milliseconds: 90), () {
        if (mounted) _setDown(false);
      });
    }
    widget.onTap!();
  }

  @override
  void didUpdateWidget(covariant PressScale oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_enabled) {
      _keyboardRelease?.cancel();
      _down = false;
      _focused = false;
    }
  }

  @override
  void dispose() {
    _keyboardRelease?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_enabled) return widget.child;
    final reduced = Motion.reduced(context);
    return Semantics(
      button: true,
      child: FocusableActionDetector(
        enabled: widget.onTap != null,
        mouseCursor: SystemMouseCursors.click,
        shortcuts: const <ShortcutActivator, Intent>{
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
        },
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              _activate();
              return null;
            },
          ),
        },
        onShowFocusHighlight: (value) {
          if (_focused != value) setState(() => _focused = value);
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => _setDown(true),
          onTapCancel: () => _setDown(false),
          onTapUp: (_) => _setDown(false),
          onTap: widget.onTap,
          onLongPress: widget.onLongPress,
          onLongPressStart: widget.onLongPress == null
              ? null
              : (_) => _setDown(true),
          onLongPressEnd: widget.onLongPress == null
              ? null
              : (_) => _setDown(false),
          onLongPressCancel: widget.onLongPress == null
              ? null
              : () => _setDown(false),
          child: AnimatedScale(
            scale: _down && !reduced ? widget.scale : 1,
            duration: reduced
                ? Duration.zero
                : Duration(milliseconds: _down ? 90 : 170),
            curve: _down ? Curves.easeOut : Curves.easeOutBack,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                boxShadow: _focused
                    ? [
                        BoxShadow(
                          color: Theme.of(
                            context,
                          ).colorScheme.primary.withValues(alpha: 0.35),
                          spreadRadius: 3,
                        ),
                      ]
                    : const [],
              ),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Gentle infinite vertical bob — for hero images and empty states.
class Floaty extends StatefulWidget {
  const Floaty({
    super.key,
    required this.child,
    this.amplitude = 4,
    this.period = const Duration(milliseconds: 2600),
  });
  final Widget child;
  final double amplitude;
  final Duration period;

  @override
  State<Floaty> createState() => _FloatyState();
}

class _FloatyState extends State<Floaty> with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  bool _canAnimate = false;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: widget.period);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant Floaty oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.period != widget.period) {
      _c.stop();
      _c.duration = widget.period;
    }
    _syncAnimation();
  }

  void _syncAnimation() {
    _canAnimate =
        !Motion.reduced(context) &&
        TickerMode.of(context) &&
        widget.amplitude != 0 &&
        widget.period > Duration.zero;
    if (_canAnimate) {
      if (!_c.isAnimating) _c.repeat();
    } else {
      _c.stop();
      _c.value = 0;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_canAnimate) return widget.child;
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) => Transform.translate(
        offset: Offset(
          0,
          (math.cos(_c.value * math.pi * 2) - 1) * widget.amplitude / 2,
        ),
        child: child,
      ),
      child: widget.child,
    );
  }
}

/// Tween-animated numeric text; counts up from 0 on mount and eases between
/// subsequent values. `builder` receives the animated double.
class AnimatedNumberText extends StatelessWidget {
  const AnimatedNumberText({
    super.key,
    required this.value,
    required this.builder,
    this.duration = const Duration(milliseconds: 750),
  });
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
  const TweenedDouble({
    super.key,
    required this.value,
    required this.builder,
    this.duration = const Duration(milliseconds: 600),
  });
  final double value;
  final Widget Function(BuildContext context, double value, Widget? child)
  builder;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    if (Motion.reduced(context)) {
      return builder(context, value.clamp(0.0, 1.0), null);
    }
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
  static void burst(
    BuildContext context, {
    int count = 90,
    List<Color>? colors,
    Duration lifetime = const Duration(milliseconds: 1700),
    bool sound = true,
  }) {
    Motion.success(sound: sound);
    if (Motion.reduced(context) || count <= 0 || lifetime <= Duration.zero) {
      return;
    }
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    late final OverlayEntry entry;
    var removed = false;
    void removeEntry() {
      if (removed) return;
      removed = true;
      entry.remove();
      entry.dispose();
    }

    entry = OverlayEntry(
      builder: (_) => IgnorePointer(
        child: RepaintBoundary(
          child: _ConfettiLayer(
            count: count,
            lifetime: lifetime,
            colors: colors != null && colors.isNotEmpty
                ? colors
                : const [
                    Color(0xFF0E5B4F),
                    Color(0xFF147D6E),
                    Color(0xFFB8860B),
                    Color(0xFFE4C666),
                    Color(0xFF1D4E89),
                    Color(0xFFC0392B),
                  ],
            onDone: removeEntry,
          ),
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
  const _ConfettiLayer({
    required this.count,
    required this.colors,
    required this.lifetime,
    required this.onDone,
  });
  final int count;
  final List<Color> colors;
  final Duration lifetime;
  final VoidCallback onDone;

  @override
  State<_ConfettiLayer> createState() => _ConfettiLayerState();
}

class _ConfettiLayerState extends State<_ConfettiLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  bool _finished = false;
  late final List<_Particle> _parts = () {
    final r = math.Random();
    return [for (var i = 0; i < widget.count; i++) _Particle(r, widget.colors)];
  }();

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: widget.lifetime)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) _finish();
      })
      ..forward();
  }

  void _finish() {
    if (_finished) return;
    _finished = true;
    widget.onDone();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Motion.reduced(context)) {
      _c.stop();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _finish();
      });
    }
  }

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
  _ConfettiPainter({required this.t, required this.parts}) : super(repaint: t);
  final Animation<double> t;
  final List<_Particle> parts;

  @override
  void paint(Canvas canvas, Size size) {
    final time = t.value;
    final fade = time > 0.75 ? ((1 - time) / 0.25).clamp(0.0, 1.0) : 1.0;
    final paint = Paint()..style = PaintingStyle.fill;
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
      paint.color = p.color.withValues(alpha: fade);
      final r = Radius.circular(p.round ? p.size / 2 : 2);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset.zero,
            width: p.size,
            height: p.size * 0.62,
          ),
          r,
        ),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t || old.parts != parts;
}
