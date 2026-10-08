/// One earned growth stage from the bundled six-cell garden atlas.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/ui/theme.dart';

class GardenStageArtwork extends StatelessWidget {
  const GardenStageArtwork({
    super.key,
    required this.stage,
    this.height = 120,
    this.width,
  }) : assert(height > 0),
       assert(width == null || width > 0);

  final int stage;
  final double height;
  final double? width;
  static const assetName = 'garden_growth_atlas_v1';
  static const asset = 'assets/img/$assetName.png';

  // The original artwork has three equal columns and a row seam at 468 px.
  // Keep that source geometry intact instead of assuming square atlas cells.
  static const _atlasWidth = 1536.0;
  static const _atlasHeight = 1024.0;
  static const _cellWidth = 512.0;
  static const _rowSeam = 468.0;

  static Rect sourceRectForStage(int stage) {
    final cell = stage.clamp(0, 5);
    final top = cell < 3 ? 0.0 : _rowSeam;
    return Rect.fromLTWH(
      cell % 3 * _cellWidth,
      top,
      _cellWidth,
      cell < 3 ? _rowSeam : _atlasHeight - _rowSeam,
    );
  }

  @override
  Widget build(BuildContext context) {
    final source = sourceRectForStage(stage);
    return ExcludeSemantics(
      child: SizedBox(
        height: height,
        width: width ?? height,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final scale = math.min(
              constraints.maxWidth / source.width,
              constraints.maxHeight / source.height,
            );
            final cellWidth = source.width * scale;
            final cellHeight = source.height * scale;
            final radius = math.min(16.0, math.min(cellWidth, cellHeight) * .2);
            // Native clipping reveals only this stage's complete source cell.
            // Every stage shares one bounded image decode through ImageCache.
            return ClipRRect(
              borderRadius: BorderRadius.circular(radius),
              child: ColoredBox(
                color: const Color(0xFFF6F1E5),
                child: Center(
                  child: SizedBox(
                    width: cellWidth,
                    height: cellHeight,
                    child: ClipRect(
                      key: const ValueKey('garden-stage-cell'),
                      child: OverflowBox(
                        minWidth: _atlasWidth * scale,
                        maxWidth: _atlasWidth * scale,
                        minHeight: _atlasHeight * scale,
                        maxHeight: _atlasHeight * scale,
                        alignment: Alignment(
                          source.left / (_atlasWidth - source.width) * 2 - 1,
                          source.top / (_atlasHeight - source.height) * 2 - 1,
                        ),
                        child: Image.asset(
                          asset,
                          key: const ValueKey('garden-stage-atlas'),
                          width: _atlasWidth * scale,
                          height: _atlasHeight * scale,
                          fit: BoxFit.fill,
                          cacheWidth: 1536,
                          filterQuality: FilterQuality.medium,
                          excludeFromSemantics: true,
                          frameBuilder: (context, child, frame, synchronous) =>
                              frame == null ? _placeholder(scale) : child,
                          errorBuilder: (context, error, stackTrace) =>
                              _placeholder(scale),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _placeholder(double scale) => SizedBox(
    width: _atlasWidth * scale,
    height: _atlasHeight * scale,
    child: Column(
      children: [
        for (var row = 0; row < 2; row++)
          Row(
            children: [
              for (var column = 0; column < 3; column++)
                SizedBox(
                  width: _cellWidth * scale,
                  height:
                      (row == 0 ? _rowSeam : _atlasHeight - _rowSeam) * scale,
                  child: Icon(
                    Icons.park_outlined,
                    size: _cellWidth * scale * .4,
                    color: AppTheme.emerald,
                  ),
                ),
            ],
          ),
      ],
    ),
  );
}
