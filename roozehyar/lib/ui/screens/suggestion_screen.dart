/// «گزارش امروز» + «پیشنهاد وعده بعدی» (spec screens 18–19). Deterministic
/// suggestions with reasoning; quality layer, not just low-carb success.
library;

import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/ui/theme.dart';
import '../../data/models.dart';
import '../../domain/food/food.dart';
import '../../domain/nutrition/nutrition_engine.dart';
import '../../domain/recommendation/recommender.dart';
import '../../state/app_state.dart';
import '../motion.dart';
import '../widgets/common.dart';
import '../widgets/food_artwork.dart';

class SuggestionScreen extends StatelessWidget {
  const SuggestionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final consumed = s.todayTotals;
    final t = s.targets;
    final groups = <FoodGroup>{};
    for (final m in s.data.mealsFor(todayKey())) {
      for (final i in m.items) {
        final f = s.foodById(i.foodId);
        if (f != null) groups.add(f.group);
      }
    }
    final quality = assessDayQuality(
      consumed: consumed,
      targets: t,
      distinctFoodGroups: groups.length,
    );
    final sugg = suggestNextMeal(
      mode: s.data.profile.mode,
      consumedToday: consumed,
      targets: t,
      db: AppState.foods,
      allergensFa: s.data.profile.allergensFa,
      budget: s.data.profile.budget,
    );
    return Scaffold(
      appBar: const PersianAppBar(
        title: 'پیشنهاد وعده بعدی',
        subtitle: 'متناسب با هدف امروز و سفره ایرانی',
      ),
      body: ConceptBackdrop(
        sceneAsset: 'page_scene_food',
        decorationAsset: 'page_decor_food',
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (sugg.isNotEmpty) ...[
              FadeSlideIn(
                child: _SuggestionCard(suggestion: sugg.first, featured: true),
              ),
              const SizedBox(height: 20),
            ] else ...[
              const FoodArtwork(
                asset: null,
                label: 'پیشنهاد وعده بعدی',
                height: 220,
                preview: false,
              ),
              const SizedBox(height: 14),
              const SoftCard(
                child: Text(
                  'فعلاً گزینه‌ای مطابق تنظیماتت پیدا نشد. ترجیحات غذایی و حساسیت‌هایت را در تنظیمات بررسی کن.',
                  style: TextStyle(height: 1.8),
                ),
              ),
              const SizedBox(height: 20),
            ],
            SoftCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.wb_sunny_outlined,
                        size: 20,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'جای این وعده در امروزت',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'امروز ${Fmt.n((t.kcal - consumed.kcal).clamp(0, 9999).round())} کیلوکالری و '
                    '${Fmt.n((t.protein - consumed.protein).clamp(0, 999).round())} گرم پروتئین تا هدفت باقی مانده.',
                    style: const TextStyle(fontSize: 14, height: 1.8),
                  ),
                  if (!quality.ok) ...[
                    const SizedBox(height: 8),
                    for (final i in quality.issuesFa)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.info_outline,
                              size: 16,
                              color: AppTheme.gold,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                i,
                                style: const TextStyle(
                                  fontSize: 13,
                                  height: 1.6,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ],
              ),
            ),
            if (sugg.length > 1) ...[
              const SizedBox(height: 20),
              const DecorDivider(label: 'گزینه‌های مناسب'),
              for (final g in sugg.skip(1))
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: _SuggestionCard(suggestion: g),
                ),
            ],
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.teal.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Text(
                'هیچ‌وقت برای جبران پرخوری، فست تنبیهی توصیه نمی‌کنیم. '
                'فردا یک شروع تازه است.',
                style: TextStyle(fontSize: 12, height: 1.7),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SuggestionCard extends StatelessWidget {
  const _SuggestionCard({required this.suggestion, this.featured = false});

  final Suggestion suggestion;
  final bool featured;

  @override
  Widget build(BuildContext context) {
    final nutrients = suggestion.food.forGrams(suggestion.grams);
    final primary = Theme.of(context).colorScheme.primary;
    return SoftCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (featured) ...[
            Row(
              children: [
                Icon(Icons.restaurant_menu_rounded, color: primary, size: 20),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'برای وعده بعدت',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],
          FoodArtwork(
            food: suggestion.food,
            asset: suggestion.food.image,
            label: suggestion.food.nameFa,
            height: featured ? 270 : 200,
          ),
          const SizedBox(height: 18),
          Text(
            suggestion.food.nameFa,
            style: TextStyle(
              fontSize: featured ? 22 : 18,
              height: 1.6,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'برای مقدار پیشنهادی ${Fmt.n(suggestion.grams.round())} گرم',
            style: TextStyle(
              fontSize: 11,
              color: AppTheme.secondaryText(context),
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _NutritionChip(
                icon: Icons.local_fire_department_outlined,
                value: '≈ ${Fmt.n(suggestion.kcal.round())}',
                label: 'کیلوکالری',
              ),
              _NutritionChip(
                icon: Icons.fitness_center_rounded,
                value: '${Fmt.n(nutrients.protein.round())} گرم',
                label: 'پروتئین',
              ),
              _NutritionChip(
                icon: Icons.grain_rounded,
                value: '${Fmt.n(nutrients.netCarbs.round())} گرم',
                label: 'کربو خالص',
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: primary.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.lightbulb_outline_rounded, size: 19, color: primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'چرا؟ ${suggestion.reasonFa}',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppTheme.secondaryText(context),
                      height: 1.8,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 9),
          Text(
            suggestion.food.confidence.labelFa,
            style: TextStyle(
              fontSize: 10,
              color: AppTheme.tertiaryText(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _NutritionChip extends StatelessWidget {
  const _NutritionChip({
    required this.icon,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: AppTheme.subtleSurface(context),
      border: Border.all(color: AppTheme.subtleBorder(context)),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 8),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                label,
                style: TextStyle(
                  fontSize: 10,
                  color: AppTheme.secondaryText(context),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
