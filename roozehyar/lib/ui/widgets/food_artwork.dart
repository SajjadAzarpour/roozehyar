import 'package:flutter/material.dart';

import '../../core/ui/theme.dart';
import '../../data/food_recipes.dart';
import '../../domain/food/food.dart';
import '../motion.dart';
import 'common.dart';
import 'food_preparation_details.dart';

/// Opens the same food detail view from artwork or an explicit recipe button.
/// A missing photo keeps ingredients and saved steps available without
/// substituting an illustration of an unrelated dish.
Future<void> showFoodDetail(
  BuildContext context, {
  required String label,
  String? asset,
  Food? food,
  FoodPreparation? preparation,
}) {
  FocusScope.of(context).unfocus();
  Motion.reveal();
  final resolvedFood =
      food ?? (preparation == null ? bundledFoodWithExactName(label) : null);
  final details =
      preparation ??
      (resolvedFood == null
          ? const FoodPreparation(
              ingredientsNote: 'برای این تصویر مواد اولیه‌ای ثبت نشده است.',
              stepsNote: 'این تصویر دستور تهیه ثبت‌شده‌ای ندارد.',
            )
          : preparationForFood(resolvedFood));
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'بستن تصویر',
    transitionDuration: Motion.reduced(context)
        ? Duration.zero
        : const Duration(milliseconds: 220),
    transitionBuilder: (_, animation, __, child) =>
        FadeTransition(opacity: animation, child: child),
    pageBuilder: (context, _, __) => Directionality(
      textDirection: TextDirection.rtl,
      child: Dialog.fullscreen(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        semanticsLabel: label,
                        style: const TextStyle(
                          fontSize: 20,
                          height: 1.3,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'بستن تصویر',
                      onPressed: () {
                        Motion.dismiss();
                        Navigator.pop(context);
                      },
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  key: const ValueKey('food-detail-scroll'),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                  children: [
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 760),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (asset != null) ...[
                              ClipRRect(
                                borderRadius: BorderRadius.circular(24),
                                child: SizedBox(
                                  height:
                                      (MediaQuery.sizeOf(context).height * 0.43)
                                          .clamp(160, 430),
                                  child: InteractiveViewer(
                                    minScale: 1,
                                    maxScale: 4,
                                    child: LayoutBuilder(
                                      builder: (context, constraints) =>
                                          AppImage(
                                            asset,
                                            width: constraints.maxWidth,
                                            height: constraints.maxHeight,
                                            cacheWidth: 1440,
                                            fallback: const Icon(
                                              Icons.restaurant_rounded,
                                              size: 72,
                                            ),
                                          ),
                                    ),
                                  ),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 16,
                                ),
                                child: Text(
                                  'تصویر را با دو انگشت بزرگ کن؛ مواد و مراحل تهیه پایین‌تر هستند.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: AppTheme.secondaryText(context),
                                    fontSize: 12,
                                    height: 1.8,
                                  ),
                                ),
                              ),
                            ] else ...[
                              SoftCard(
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.restaurant_rounded,
                                      color: AppTheme.tertiaryText(context),
                                      size: 32,
                                    ),
                                    const SizedBox(width: 12),
                                    const Expanded(
                                      child: Text(
                                        'تصویر این دستور هنوز ثبت نشده است.',
                                        style: TextStyle(height: 1.8),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                            ],
                            FoodPreparationDetails(
                              preparation: details,
                              food: resolvedFood,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Gives the complete dish room to breathe, with an optional larger view.
class FoodArtwork extends StatelessWidget {
  const FoodArtwork({
    super.key,
    required this.asset,
    required this.label,
    this.height = 180,
    this.width,
    this.preview = true,
    this.food,
    this.preparation,
  });

  final String? asset;
  final String label;
  final double height;
  final double? width;
  final bool preview;
  final Food? food;
  final FoodPreparation? preparation;

  void _open(BuildContext context) {
    showFoodDetail(
      context,
      asset: asset,
      label: label,
      food: food,
      preparation: preparation,
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final interactive =
        preview && (asset != null || food != null || preparation != null);
    final stage = SizedBox(
      height: height,
      width: width ?? double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                radius: 0.85,
                colors: dark
                    ? const [Color(0xFF35463A), Color(0xFF1B3029)]
                    : const [Color(0xFFFFFCF2), Color(0xFFECEBD8)],
              ),
            ),
          ),
          PositionedDirectional(
            top: -8,
            end: -8,
            child: AppImage(
              'tile_ornament_corner',
              height: 82,
              width: 82,
              opacity: dark ? 0.12 : 0.20,
              cacheWidth: 164,
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: asset == null
                ? Center(
                    child: Icon(
                      Icons.restaurant_rounded,
                      size: 48,
                      color: AppTheme.tertiaryText(context),
                    ),
                  )
                : AppImage(
                    asset!,
                    height: height - 16,
                    width: double.infinity,
                    cacheWidth: 800,
                    fallback: Icon(
                      Icons.restaurant_rounded,
                      size: 48,
                      color: AppTheme.tertiaryText(context),
                    ),
                  ),
          ),
          if (interactive)
            PositionedDirectional(
              end: 8,
              bottom: 8,
              child: Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: Theme.of(
                    context,
                  ).colorScheme.surface.withValues(alpha: 0.94),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.open_in_full_rounded,
                  size: 16,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
        ],
      ),
    );
    return Semantics(
      label: interactive ? 'نمایش تصویر و دستور تهیه $label' : label,
      button: interactive,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: interactive
            ? Material(
                color: Colors.transparent,
                child: InkWell(onTap: () => _open(context), child: stage),
              )
            : stage,
      ),
    );
  }
}
