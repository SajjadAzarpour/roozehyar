/// Shared UI building blocks: state scope, decorations, cards, ring charts.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/ui/theme.dart';
import '../../state/app_state.dart';
import '../motion.dart';

/// InheritedNotifier wrapper so screens can `AppScope.of(context)` and rebuild
/// on state change without a state-management package.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
      : super(notifier: state);

  static AppState of(BuildContext context) {
    final w = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(w != null, 'AppScope not found in widget tree');
    return w!.notifier!;
  }
}

/// Push a route that still sees the AppScope (routes are new contexts, so we
/// re-wrap with the same state instance). Uses a fade-through slide so the
/// destination feels like it grows in rather than slabbing on.
Future<T?> pushScoped<T>(BuildContext context, Widget page) {
  final state = AppScope.of(context);
  Motion.selection();
  return Navigator.push<T>(
    context,
    PageRouteBuilder<T>(
      transitionDuration: const Duration(milliseconds: 320),
      reverseTransitionDuration: const Duration(milliseconds: 240),
      transitionsBuilder: (_, anim, __, child) {
        if (Motion.reduced(context)) {
          return FadeTransition(opacity: anim, child: child);
        }
        return FadeTransition(
          opacity: Tween(begin: 0.0, end: 1.0)
              .animate(CurvedAnimation(parent: anim, curve: const Interval(0, 0.8, curve: Curves.easeOut))),
          child: SlideTransition(
            position: Tween(begin: const Offset(0, 0.035), end: Offset.zero)
                .animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
            child: ScaleTransition(
              scale: Tween(begin: 0.975, end: 1.0)
                  .animate(CurvedAnimation(parent: anim, curve: Curves.easeOutBack)),
              child: child,
            ),
          ),
        );
      },
      pageBuilder: (_, __, ___) => AppScope(state: state, child: page),
    ),
  );
}

/// Persian garden arch clip (rounded keyhole arch).
class ArchClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final w = size.width, h = size.height;
    final p = Path();
    final straight = h * 0.42;
    p.moveTo(0, h);
    p.lineTo(0, straight + h * 0.18);
    p.cubicTo(0, h * 0.16, w * 0.2, 0, w / 2, 0);
    p.cubicTo(w * 0.8, 0, w, h * 0.16, w, straight + h * 0.18);
    p.lineTo(w, h);
    p.close();
    return p;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> old) => false;
}

class DecorDivider extends StatelessWidget {
  const DecorDivider({super.key, this.label});
  final String? label;
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(child: Divider()),
        if (label != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(label!,
                style: TextStyle(
                    color: AppTheme.gold,
                    fontSize: 13,
                    fontWeight: FontWeight.w500)),
          ),
        const Expanded(child: Divider()),
      ],
    );
  }
}

/// Soft white card with gold hairline (matches concept screens). Tappable
/// cards get a springy press-scale; all cards gently lift their shadow on
/// interaction. `stagger` plays a one-time fade+slide entrance.
class SoftCard extends StatelessWidget {
  const SoftCard(
      {super.key,
      required this.child,
      this.padding = const EdgeInsets.all(16),
      this.onTap,
      this.stagger = 0});
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final int stagger;

  @override
  Widget build(BuildContext context) {
    final card = _ElevatingCard(
      onTap: onTap,
      child: Padding(padding: padding, child: child),
    );
    if (stagger == 0) return card;
    return FadeSlideIn(index: stagger, child: card);
  }
}

class _ElevatingCard extends StatefulWidget {
  const _ElevatingCard({required this.child, this.onTap});
  final Widget child;
  final VoidCallback? onTap;
  @override
  State<_ElevatingCard> createState() => _ElevatingCardState();
}

class _ElevatingCardState extends State<_ElevatingCard> {
  static const goldHint = Color(0xFFE4C666);
  bool _hover = false;
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final interactive = widget.onTap != null;
    final target = (_hover || _down) ? 8.0 : 3.0;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: interactive ? target : 0),
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOut,
      builder: (context, lift, _) => Card(
        elevation: lift,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: goldHint),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: widget.onTap,
          onTapDown: interactive ? (_) => setState(() => _down = true) : null,
          onTapUp: interactive ? (_) => setState(() => _down = false) : null,
          onTapCancel:
              interactive ? () => setState(() => _down = false) : null,
          onHover: interactive ? (v) => setState(() => _hover = v) : null,
          child: AnimatedScale(
            scale: _down ? 0.98 : 1,
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOut,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

class ProgressRing extends StatelessWidget {
  const ProgressRing({
    super.key,
    required this.value,
    this.size = 190,
    this.stroke = 14,
    required this.child,
    this.color,
  });
  final double value; // 0..1+
  final double size;
  final double stroke;
  final Widget child;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = color ?? theme.colorScheme.primary;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.clamp(0.0, 1.0)),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _RingPainter(
              value: v,
              color: c,
              track: c.withValues(alpha: 0.14),
              stroke: stroke),
          child: Center(child: child),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(
      {required this.value,
      required this.color,
      required this.track,
      required this.stroke});
  final double value;
  final Color color;
  final Color track;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset(stroke / 2, stroke / 2) &
        Size(size.width - stroke, size.height - stroke);
    final trackPaint = Paint()
      ..color = track
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    final valuePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, 2 * math.pi, false, trackPaint);
    if (value > 0) {
      canvas.drawArc(rect, -math.pi / 2, 2 * math.pi * value, false, valuePaint);
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value || old.color != color;
}

/// Macro bar: label, value/target, colored bar.
class MacroBar extends StatelessWidget {
  const MacroBar({
    super.key,
    required this.label,
    required this.value,
    required this.target,
    required this.color,
    this.unit = ' گ',
  });
  final String label;
  final double value;
  final double target;
  final Color color;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ratio = target <= 0 ? 0.0 : (value / target).clamp(0.0, 1.0);
    return Row(
      children: [
        SizedBox(
            width: 74,
            child: Text(label,
                style: const TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w500))),
        Expanded(
          child: TweenedDouble(
            value: ratio,
            duration: const Duration(milliseconds: 800),
            builder: (context, r, _) => LayoutBuilder(builder: (context, c) {
              return Stack(
                children: [
                  Container(
                    height: 10,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(6),
                      color: color.withValues(alpha: 0.14),
                    ),
                  ),
                  Container(
                    height: 10,
                    width: c.maxWidth * r,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(6),
                      gradient: LinearGradient(colors: [
                        color,
                        color.withValues(alpha: 0.65)
                      ]),
                    ),
                  ),
                ],
              );
            }),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 86,
          child: AnimatedNumberText(
            value: value,
            builder: (context, v) => Text(
              Fmt.num('${v.round()}$unit / ${target.round()}$unit'),
              style: TextStyle(fontSize: 12, color: theme.hintColor),
            ),
          ),
        ),
      ],
    );
  }
}

class ConfidenceChip extends StatelessWidget {
  const ConfidenceChip({super.key, required this.level});
  final dynamic level; // Confidence
  @override
  Widget build(BuildContext context) {
    final label = level.labelFa as String;
    final color = switch (level.toString()) {
      'Confidence.high' => AppTheme.teal,
      'Confidence.medium' => AppTheme.gold,
      _ => AppTheme.saffron,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color),
      ),
      child: Text(label,
          style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w500)),
    );
  }
}

/// Asset image with safe sizing; falls back gracefully if missing.
class AppImage extends StatelessWidget {
  const AppImage(this.name, {super.key, this.height = 120, this.width});
  final String name;
  final double height;
  final double? width;
  @override
  Widget build(BuildContext context) {
    return Image.asset(
      Assets.img(name),
      height: height,
      width: width,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) =>
          SizedBox(height: height, width: width ?? height),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState(
      {super.key, required this.image, required this.text, this.action});
  final String image;
  final String text;
  final Widget? action;
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: FadeSlideIn(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Floaty(child: AppImage(image, height: 150)),
              const SizedBox(height: 14),
              Text(text,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 15, height: 1.6)),
              if (action != null) ...[const SizedBox(height: 16), action!],
            ],
          ),
        ),
      ),
    );
  }
}

/// Small stat tile for dashboard grids.
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.title,
    required this.value,
    this.sub,
    this.color,
  });
  final String title;
  final String value;
  final String? sub;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SoftCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 12)),
          const SizedBox(height: 4),
          Text(value,
              style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: color ?? theme.colorScheme.primary)),
          if (sub != null)
            Text(sub!, style: const TextStyle(fontSize: 11)),
        ],
      ),
    );
  }
}
