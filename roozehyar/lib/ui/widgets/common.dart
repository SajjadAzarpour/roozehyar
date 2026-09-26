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

  /// Non-asserting variant for widgets that also render in bare test trees.
  static AppState? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()?.notifier;
}

/// Shared visual stage for the concept screens. Keeping this in one widget
/// makes every feature feel like part of the same Persian garden while still
/// leaving the content scrollable and fully native/editor-authored.
class ConceptBackdrop extends StatelessWidget {
  const ConceptBackdrop({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          Assets.img('persian_garden_archway_background'),
          fit: BoxFit.cover,
          opacity: AlwaysStoppedAnimation(dark ? 0.08 : 0.24),
          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
        ),
        ColoredBox(
          color: dark
              ? const Color(0xD90B1714)
              : AppTheme.cream.withValues(alpha: 0.78),
        ),
        child,
      ],
    );
  }
}

/// A large visual header used for the concept's destination-first dashboard
/// cards. The artwork is deliberately decorative; all live data and actions
/// remain real Flutter widgets layered above it.
class ConceptHero extends StatelessWidget {
  const ConceptHero({
    super.key,
    required this.asset,
    required this.title,
    required this.subtitle,
    this.center,
    this.action,
    this.height = 228,
  });

  final String asset;
  final String title;
  final String subtitle;
  final Widget? center;
  final Widget? action;
  final double height;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Card(
      clipBehavior: Clip.antiAlias,
      elevation: 5,
      shadowColor: AppTheme.emeraldDark.withValues(alpha: 0.18),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: Container(
        height: height,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: dark
                ? const [Color(0xFF123D34), Color(0xFF0C211C)]
                : const [Color(0xFFFDF8E9), Color(0xFFE4F1E1)],
          ),
        ),
        child: Stack(
          children: [
            PositionedDirectional(
              end: -28,
              bottom: -12,
              child: Opacity(
                opacity: dark ? 0.82 : 0.94,
                child: AppImage(
                  asset,
                  height: height * 0.98,
                  width: height * 0.98,
                  cacheWidth: (height * 3).round(),
                ),
              ),
            ),
            PositionedDirectional(
              start: 20,
              top: 18,
              end: height * 0.48,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: dark ? Colors.white : AppTheme.emeraldDark,
                      fontWeight: FontWeight.w800,
                      fontSize: 21,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: dark
                          ? Colors.white70
                          : AppTheme.ink.withValues(alpha: 0.72),
                      fontSize: 12,
                      height: 1.7,
                    ),
                  ),
                  if (center != null) ...[const SizedBox(height: 10), center!],
                  if (action != null) ...[const SizedBox(height: 10), action!],
                ],
              ),
            ),
            PositionedDirectional(
              start: 16,
              bottom: 10,
              child: ExcludeSemantics(
                child: AppImage(
                  'gold_sparkle_particles',
                  height: 48,
                  opacity: dark ? 0.45 : 0.7,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Deep-emerald arched app bar matching the design concepts (screens 5, 9,
/// 22, 25): dark-green gradient band, rounded bottom edge, white Persian
/// title over a gold subtitle line.
class PersianAppBar extends StatelessWidget implements PreferredSizeWidget {
  const PersianAppBar({
    super.key,
    required this.title,
    this.subtitle,
    this.actions,
    this.lead,
    this.bottom,
    this.height = 120,
  });
  final String title;
  final String? subtitle;
  final List<Widget>? actions;
  final Widget? lead;
  final PreferredSizeWidget? bottom;
  final double height;

  @override
  Size get preferredSize =>
      Size.fromHeight(height + (bottom?.preferredSize.height ?? 0));

  @override
  Widget build(BuildContext context) {
    final canPop = ModalRoute.of(context)?.canPop ?? false;
    return AppBar(
      toolbarHeight: height,
      automaticallyImplyLeading: false,
      backgroundColor: Colors.transparent,
      elevation: 6,
      shadowColor: AppTheme.emeraldDark.withValues(alpha: 0.35),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(26)),
      ),
      flexibleSpace: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.vertical(
            bottom: Radius.circular(26),
          ),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: isDark(context)
                ? const [
                    Color(0xFF062B24),
                    AppTheme.emeraldDark,
                    Color(0xFF0E5B4F),
                  ]
                : const [AppTheme.emeraldDark, AppTheme.emerald, AppTheme.teal],
          ),
        ),
        child: const Stack(
          children: [
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 48,
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: AppImage(
                    'header_tile_pattern',
                    height: 48,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    alignment: Alignment.bottomCenter,
                    opacity: 0.12,
                    cacheWidth: 768,
                  ),
                ),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: EdgeInsets.only(bottom: 4),
                child: AppImage(
                  'persian_divider_flourish',
                  height: 22,
                  opacity: 0.55,
                ),
              ),
            ),
          ],
        ),
      ),
      leading:
          lead ??
          (canPop
              ? IconButton(
                  icon: const Icon(Icons.arrow_forward),
                  onPressed: () => Navigator.of(context).maybePop(),
                )
              : null),
      title: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 20,
            ),
          ),
          if (subtitle != null)
            Text(
              subtitle!,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppTheme.goldLight,
                fontSize: 12,
                height: 1.4,
              ),
            ),
        ],
      ),
      titleTextStyle: null,
      iconTheme: const IconThemeData(color: Colors.white),
      actions: actions,
      bottom: bottom,
    );
  }

  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;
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
          opacity: Tween(begin: 0.0, end: 1.0).animate(
            CurvedAnimation(
              parent: anim,
              curve: const Interval(0, 0.8, curve: Curves.easeOut),
            ),
          ),
          child: SlideTransition(
            position: Tween(begin: const Offset(0, 0.035), end: Offset.zero)
                .animate(
                  CurvedAnimation(parent: anim, curve: Curves.easeOutCubic),
                ),
            child: ScaleTransition(
              scale: Tween(begin: 0.975, end: 1.0).animate(
                CurvedAnimation(parent: anim, curve: Curves.easeOutBack),
              ),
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
        Expanded(
          child: Divider(color: AppTheme.goldLight.withValues(alpha: 0.5)),
        ),
        if (label != null) ...[
          _SectionOrnament(
            mirrored: Directionality.of(context) == TextDirection.rtl,
          ),
          Flexible(
            flex: 4,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                label!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppTheme.gold,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          _SectionOrnament(
            mirrored: Directionality.of(context) != TextDirection.rtl,
          ),
        ],
        Expanded(
          child: Divider(color: AppTheme.goldLight.withValues(alpha: 0.5)),
        ),
      ],
    );
  }
}

class _SectionOrnament extends StatelessWidget {
  const _SectionOrnament({required this.mirrored});
  final bool mirrored;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Transform.flip(
        flipX: mirrored,
        child: SizedBox(
          width: 22,
          height: 32,
          child: ClipRect(
            child: OverflowBox(
              alignment: Alignment.centerLeft,
              minWidth: 52,
              maxWidth: 52,
              minHeight: 52,
              maxHeight: 52,
              child: AppImage(
                'garden_ornament_corner_pair',
                width: 52,
                height: 52,
                cacheWidth: 156,
                fallback: Align(
                  alignment: Alignment.centerLeft,
                  child: Icon(
                    Icons.local_florist,
                    size: 18,
                    color: AppTheme.gold,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Soft white card with gold hairline (matches concept screens). Tappable
/// cards get a springy press-scale; all cards gently lift their shadow on
/// interaction. `stagger` plays a one-time fade+slide entrance.
class SoftCard extends StatelessWidget {
  const SoftCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.stagger = 0,
  });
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
        color: Theme.of(context).brightness == Brightness.dark
            ? const Color(0xF2182924)
            : Colors.white.withValues(alpha: 0.91),
        surfaceTintColor: Colors.transparent,
        elevation: lift,
        shadowColor: AppTheme.emeraldDark.withValues(alpha: 0.12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: goldHint),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: widget.onTap,
          onTapDown: interactive ? (_) => setState(() => _down = true) : null,
          onTapUp: interactive ? (_) => setState(() => _down = false) : null,
          onTapCancel: interactive ? () => setState(() => _down = false) : null,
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
            stroke: stroke,
          ),
          child: Center(child: child),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.value,
    required this.color,
    required this.track,
    required this.stroke,
  });
  final double value;
  final Color color;
  final Color track;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final rect =
        Offset(stroke / 2, stroke / 2) &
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
      canvas.drawArc(
        rect,
        -math.pi / 2,
        2 * math.pi * value,
        false,
        valuePaint,
      );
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
          child: Text(
            label,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
          ),
        ),
        Expanded(
          child: TweenedDouble(
            value: ratio,
            duration: const Duration(milliseconds: 800),
            builder: (context, r, _) => LayoutBuilder(
              builder: (context, c) {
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
                        gradient: LinearGradient(
                          colors: [color, color.withValues(alpha: 0.65)],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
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
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          color: color,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}

/// Asset image with safe sizing; falls back gracefully if missing.
class AppImage extends StatelessWidget {
  const AppImage(
    this.name, {
    super.key,
    this.height = 120,
    this.width,
    this.fit = BoxFit.contain,
    this.alignment = Alignment.center,
    this.opacity = 1,
    this.cacheWidth,
    this.fallback,
  });
  final String name;
  final double height;
  final double? width;
  final BoxFit fit;
  final AlignmentGeometry alignment;
  final double opacity;
  final int? cacheWidth;
  final Widget? fallback;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      Assets.img(name),
      height: height,
      width: width,
      fit: fit,
      alignment: alignment,
      opacity: opacity == 1 ? null : AlwaysStoppedAnimation(opacity),
      cacheWidth: cacheWidth,
      excludeFromSemantics: true,
      errorBuilder: (_, __, ___) => SizedBox(
        height: height,
        width: width ?? height,
        child: fallback == null ? null : Center(child: fallback),
      ),
    );
  }
}

class MissionMarker extends StatelessWidget {
  const MissionMarker({
    super.key,
    required this.id,
    required this.done,
    this.size = 32,
  });

  final String id;
  final bool done;
  final double size;

  @override
  Widget build(BuildContext context) {
    final image = switch (id) {
      'log_one' => 'mission_checkin_bell',
      'water' => 'mission_water_drop',
      _ => null,
    };
    final icon = Icon(
      done ? Icons.check_circle : Icons.circle_outlined,
      size: 18,
      color: done ? AppTheme.emerald : Theme.of(context).hintColor,
    );
    return Semantics(
      label: done ? 'انجام شده' : 'انجام نشده',
      child: SizedBox.square(
        dimension: size,
        child: image == null
            ? icon
            : Stack(
                children: [
                  AppImage(
                    image,
                    height: size,
                    width: size,
                    cacheWidth: (size * 3).round(),
                    fallback: icon,
                  ),
                  if (done)
                    PositionedDirectional(
                      end: 0,
                      bottom: 0,
                      child: Container(
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surface,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.check_circle,
                          size: 14,
                          color: AppTheme.emerald,
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

class WalkingHabitHint extends StatelessWidget {
  const WalkingHabitHint({super.key});

  @override
  Widget build(BuildContext context) {
    // Optional Health Connect peek — never prompts, never persists. When the
    // user granted access via Settings, the hint becomes a real counter.
    final steps = AppScope.maybeOf(context)?.healthPeek?.steps;
    final message = steps != null && steps > 0
        ? 'امروز ${Fmt.n(steps)} قدم برداشتی — ادامه بده'
        : 'پیشنهاد اختیاری: کمی قدم زدن، اگر حالت خوب است';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          const AppImage(
            'mission_walk_foot',
            height: 32,
            width: 32,
            cacheWidth: 96,
            fallback: Icon(Icons.directions_walk, color: AppTheme.teal),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).hintColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.image,
    required this.text,
    this.action,
  });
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
              Text(
                text,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 15, height: 1.6),
              ),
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
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: color ?? theme.colorScheme.primary,
            ),
          ),
          if (sub != null) Text(sub!, style: const TextStyle(fontSize: 11)),
        ],
      ),
    );
  }
}
