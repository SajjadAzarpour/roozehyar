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
import '../widgets/common.dart';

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
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SoftCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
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
                              style: const TextStyle(fontSize: 13, height: 1.6),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          const DecorDivider(label: 'گزینه‌های مناسب'),
          for (final g in sugg)
            SoftCard(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  if (g.food.image != null)
                    AppImage(g.food.image!, height: 60)
                  else
                    const AppImage('recipe_ingredients_cluster', height: 60),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          g.food.nameFa,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'چرا؟ ${g.reasonFa}',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.secondaryText(context),
                            height: 1.6,
                          ),
                        ),
                        Text(
                          '≈ ${Fmt.n(g.kcal.round())} کیلوکالری',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 12),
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
    );
  }
}
