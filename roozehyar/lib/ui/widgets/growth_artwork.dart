/// Native, reusable artwork for Fastino's sky garden and profile.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/ui/theme.dart';

const gardenInk = Color(0xFF173F38);
const gardenGold = Color(0xFFD7AF59);
const gardenCream = Color(0xFFFFF7E4);
const gardenEmerald = Color(0xFF087152);

/// The atlas stays bundled and is cropped in the painter without stretching a
/// character or creating twelve separately decoded images.
class GameAvatar extends StatefulWidget {
  const GameAvatar({
    super.key,
    required this.avatarId,
    this.size = 56,
    this.showFrame = true,
    this.frameId,
    this.locked = false,
    this.semanticsLabel,
  });

  final String avatarId;
  final double size;
  final bool showFrame;
  final String? frameId;
  final bool locked;
  final String? semanticsLabel;

  @override
  State<GameAvatar> createState() => _GameAvatarState();
}

class _GameAvatarState extends State<GameAvatar> {
  ImageStream? _stream;
  ImageInfo? _image;
  late final ImageStreamListener _listener = ImageStreamListener((image, _) {
    if (mounted) {
      setState(() {
        _image?.dispose();
        _image = image;
      });
    } else {
      image.dispose();
    }
  }, onError: (_, __) {});

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final stream = AssetImage(
      Assets.img('growth_avatar_atlas'),
    ).resolve(createLocalImageConfiguration(context));
    if (_stream?.key == stream.key) return;
    _stream?.removeListener(_listener);
    _stream = stream..addListener(_listener);
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    _image?.dispose();
    super.dispose();
  }

  static const _indices = {
    'sprout': 0,
    'spring_bird': 1,
    'bird': 1,
    'emerald_bird': 2,
    'gardenbird': 2,
    'garden_cat': 3,
    'cat': 3,
    'oak_squirrel': 4,
    'squirrel': 4,
    'lotus_fish': 5,
    'fish': 5,
    'blossom_fairy': 6,
    'rabbit': 6,
    'cypress_guardian': 7,
    'owl': 7,
    'moon_companion': 8,
    'fox': 8,
    'sun_guardian': 9,
    'deer': 9,
    'cloud_hero': 10,
    'crystalbird': 10,
    'simurgh': 11,
    'simorgh': 11,
  };

  @override
  Widget build(BuildContext context) {
    final index = _indices[widget.avatarId] ?? 0;
    final frame = widget.frameId != null;
    return Semantics(
      label: widget.semanticsLabel,
      image: true,
      child: SizedBox.square(
        dimension: widget.size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (widget.showFrame)
              Positioned.fill(
                child: CustomPaint(
                  painter: _LaurelFramePainter(
                    embellished: frame,
                    locked: widget.locked,
                    frameLevel:
                        int.tryParse(
                          widget.frameId?.replaceAll(RegExp(r'[^0-9]'), '') ??
                              '',
                        ) ??
                        0,
                  ),
                ),
              ),
            Padding(
              padding: EdgeInsets.all(widget.showFrame ? widget.size * .11 : 0),
              child: ClipOval(
                child: ColoredBox(
                  color: const Color(0xFFEEE5CE),
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: _image == null
                        ? Icon(
                            index == 0 ? Icons.eco : Icons.pets,
                            color: gardenEmerald,
                            size: widget.size * .43,
                          )
                        : CustomPaint(
                            painter: _AvatarAtlasPainter(
                              _image!.image,
                              index,
                              widget.locked,
                            ),
                          ),
                  ),
                ),
              ),
            ),
            if (widget.locked)
              Positioned(
                bottom: widget.size * .03,
                left: widget.size * .08,
                child: Container(
                  padding: EdgeInsets.all(widget.size * .05),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF645E51),
                    border: Border.all(color: gardenCream, width: 1.5),
                  ),
                  child: Icon(
                    Icons.lock_rounded,
                    color: Colors.white,
                    size: widget.size * .17,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _AvatarAtlasPainter extends CustomPainter {
  _AvatarAtlasPainter(this.image, this.index, this.locked);
  final ui.Image image;
  final int index;
  final bool locked;

  @override
  void paint(Canvas canvas, Size size) {
    final w = image.width / 4;
    final h = image.height / 3;
    final source = Rect.fromLTWH((index % 4) * w, (index ~/ 4) * h, w, h);
    final paint = Paint()..filterQuality = FilterQuality.medium;
    if (locked) {
      paint.colorFilter = const ColorFilter.matrix([
        .2126,
        .7152,
        .0722,
        0,
        0,
        .2126,
        .7152,
        .0722,
        0,
        0,
        .2126,
        .7152,
        .0722,
        0,
        0,
        0,
        0,
        0,
        1,
        0,
      ]);
    }
    canvas.drawImageRect(image, source, Offset.zero & size, paint);
  }

  @override
  bool shouldRepaint(_AvatarAtlasPainter old) =>
      old.image != image || old.index != index || old.locked != locked;
}

class _LaurelFramePainter extends CustomPainter {
  _LaurelFramePainter({
    this.embellished = false,
    this.locked = false,
    this.frameLevel = 0,
  });
  final bool embellished;
  final bool locked;
  final int frameLevel;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide * .415;
    final frameAccent = [
      gardenGold,
      const Color(0xFF6DBCC4),
      const Color(0xFFB395D5),
      const Color(0xFFE29487),
    ][(frameLevel ~/ 10) % 4];
    final gold = locked
        ? const Color(0xFFBEB09A)
        : embellished
        ? frameAccent
        : gardenGold;
    canvas.drawCircle(
      c.translate(0, size.height * .028),
      r,
      Paint()
        ..color = const Color(0x550E3B32)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawCircle(c, r, Paint()..color = gold);
    canvas.drawCircle(
      c,
      r - size.width * .025,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * .018
        ..color = const Color(0xFFFFEFAD),
    );
    for (final side in [-1, 1]) {
      for (var i = 0; i < 7; i++) {
        final angle = math.pi / 2 + side * (.25 + i * .22);
        final p =
            c +
            Offset(math.cos(angle), math.sin(angle)) * (r + size.width * .035);
        canvas.save();
        canvas.translate(p.dx, p.dy);
        canvas.rotate(angle + side * .55);
        final leaf = Path()
          ..moveTo(-size.width * .045, 0)
          ..quadraticBezierTo(0, -size.width * .065, size.width * .065, 0)
          ..quadraticBezierTo(0, size.width * .032, -size.width * .045, 0);
        canvas.drawPath(
          leaf,
          Paint()..color = embellished ? gold : const Color(0xFF7D983B),
        );
        canvas.drawLine(
          Offset(-size.width * .03, 0),
          Offset(size.width * .04, 0),
          Paint()
            ..color = const Color(0xFFFFDE75)
            ..strokeWidth = size.width * .008,
        );
        canvas.restore();
      }
    }
    final leaf = Path()
      ..moveTo(c.dx, size.height * .014)
      ..quadraticBezierTo(
        c.dx + size.width * .08,
        size.height * .05,
        c.dx,
        size.height * .12,
      )
      ..quadraticBezierTo(
        c.dx - size.width * .06,
        size.height * .07,
        c.dx,
        size.height * .014,
      );
    canvas.drawPath(leaf, Paint()..color = gold);
    if (frameLevel >= 30) {
      for (final x in [.18, .82]) {
        final cx = size.width * x;
        final cy = size.height * .21;
        final jewel = Path()
          ..moveTo(cx, cy - size.width * .05)
          ..lineTo(cx + size.width * .035, cy)
          ..lineTo(cx, cy + size.width * .05)
          ..lineTo(cx - size.width * .035, cy)
          ..close();
        canvas.drawPath(jewel, Paint()..color = frameAccent);
        canvas.drawPath(
          jewel,
          Paint()
            ..color = gardenCream
            ..style = PaintingStyle.stroke
            ..strokeWidth = size.width * .006,
        );
      }
    }
    if (frameLevel >= 70) {
      final crown = Path()
        ..moveTo(size.width * .34, size.height * .09)
        ..lineTo(size.width * .30, size.height * .005)
        ..lineTo(size.width * .43, size.height * .045)
        ..lineTo(size.width * .5, -size.height * .02)
        ..lineTo(size.width * .57, size.height * .045)
        ..lineTo(size.width * .70, size.height * .005)
        ..lineTo(size.width * .66, size.height * .09)
        ..close();
      canvas.drawPath(crown, Paint()..color = gold);
    }
  }

  @override
  bool shouldRepaint(_LaurelFramePainter old) =>
      old.embellished != embellished ||
      old.locked != locked ||
      old.frameLevel != frameLevel;
}

class GardenParchment extends StatelessWidget {
  const GardenParchment({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.borderRadius,
    this.color,
    this.forceLight = false,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final BorderRadius? borderRadius;
  final Color? color;
  final bool forceLight;

  @override
  Widget build(BuildContext context) {
    final dark = !forceLight && Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius ?? BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            color ?? (dark ? const Color(0xFF173D32) : gardenCream),
            color ?? (dark ? const Color(0xFF122C26) : const Color(0xFFF3E8D0)),
          ],
        ),
        border: Border.all(
          color: gardenGold.withValues(alpha: .65),
          width: 1.3,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x301A4A3F),
            blurRadius: 12,
            offset: Offset(0, 5),
          ),
          BoxShadow(
            color: Color(0x99FFFFFF),
            blurRadius: 1,
            offset: Offset(0, -1),
          ),
        ],
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: dark ? gardenCream : gardenInk),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

class GardenActionButton extends StatelessWidget {
  const GardenActionButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
  });
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(28),
      gradient: LinearGradient(
        colors: onPressed == null
            ? const [Color(0xFF7C8372), Color(0xFF686C61)]
            : const [Color(0xFF208367), Color(0xFF07583F)],
      ),
      border: Border.all(color: gardenGold, width: 1.3),
      boxShadow: const [
        BoxShadow(
          color: Color(0x33103F34),
          blurRadius: 6,
          offset: Offset(0, 3),
        ),
      ],
    ),
    child: FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: Colors.transparent,
        disabledBackgroundColor: Colors.transparent,
        foregroundColor: gardenCream,
        disabledForegroundColor: gardenCream.withValues(alpha: .8),
        shadowColor: Colors.transparent,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        minimumSize: const Size(48, 48),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[Icon(icon, size: 21), const SizedBox(width: 8)],
          Flexible(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    ),
  );
}

/// A small stone island and foliage under each level medallion.
class LevelIslandArtwork extends StatelessWidget {
  const LevelIslandArtwork({super.key, this.locked = false});
  final bool locked;
  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _IslandPainter(locked));
}

class _IslandPainter extends CustomPainter {
  _IslandPainter(this.locked);
  final bool locked;
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rock = Path()
      ..moveTo(w * .03, h * .17)
      ..lineTo(w * .95, h * .16)
      ..lineTo(w * .81, h * .58)
      ..lineTo(w * .62, h * .66)
      ..lineTo(w * .48, h)
      ..lineTo(w * .28, h * .65)
      ..lineTo(w * .15, h * .60)
      ..close();
    canvas.drawPath(
      rock,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFA4A18A), Color(0xFF777A73), Color(0xFFBCB9A1)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawLine(
      Offset(w * .28, h * .33),
      Offset(w * .4, h * .66),
      Paint()
        ..color = const Color(0xFF575E57)
        ..strokeWidth = 2,
    );
    canvas.drawLine(
      Offset(w * .67, h * .34),
      Offset(w * .58, h * .7),
      Paint()
        ..color = const Color(0xFFCFCCB6)
        ..strokeWidth = 3,
    );
    canvas.drawOval(
      Rect.fromLTWH(0, 0, w, h * .3),
      Paint()..color = const Color(0xFFE3DBBB),
    );
    canvas.drawArc(
      Rect.fromLTWH(1, 1, w - 2, h * .27),
      .06,
      math.pi - .12,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = const Color(0xFFAAA78B),
    );
    for (var i = 0; i < 11; i++) {
      final x = w * (.06 + (i * .081));
      final y = h * (.2 + math.sin(i * 1.9) * .05);
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x, y), width: 13, height: 7),
        Paint()
          ..color = locked ? const Color(0xFF7D8E60) : const Color(0xFF477D3D),
      );
      if (i % 3 == 0) {
        final stem = Path()
          ..moveTo(x, y)
          ..quadraticBezierTo(x - 8, y + h * .2, x + 1, y + h * .4);
        canvas.drawPath(
          stem,
          Paint()
            ..color = const Color(0xFF66883D)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
        canvas.drawCircle(
          Offset(x + 1, y + h * .3),
          3,
          Paint()..color = const Color(0xFFDFA9B9),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_IslandPainter old) => old.locked != locked;
}
