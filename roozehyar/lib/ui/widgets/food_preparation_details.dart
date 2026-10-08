import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/ui/theme.dart';
import '../../data/food_recipes.dart';
import '../../domain/food/food.dart';
import 'common.dart';

/// Readable native content below the enlarged food image, including the
/// reference nutrition separately from the illustrative preparation recipe.
class FoodPreparationDetails extends StatelessWidget {
  const FoodPreparationDetails({
    super.key,
    required this.preparation,
    this.food,
  });

  final FoodPreparation preparation;
  final Food? food;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (preparation.summary != null) ...[
        Text(
          preparation.summary!,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: Theme.of(context).colorScheme.primary,
            height: 1.7,
          ),
        ),
        const SizedBox(height: 14),
      ],
      _Section(
        title: 'مواد اولیه',
        icon: Icons.shopping_basket_outlined,
        content: preparation.ingredients,
        emptyNote: preparation.ingredientsNote ?? 'مواد اولیه ثبت نشده است.',
      ),
      const SizedBox(height: 16),
      _Section(
        title: 'دستور تهیه',
        icon: Icons.menu_book_rounded,
        content: preparation.steps,
        numbered: true,
        emptyNote: preparation.stepsNote ?? 'دستور تهیه ثبت نشده است.',
      ),
      if (preparation.note != null) ...[
        const SizedBox(height: 14),
        Text(
          preparation.note!,
          style: TextStyle(
            color: AppTheme.secondaryText(context),
            fontSize: 12,
            height: 1.9,
          ),
        ),
      ],
      if (food != null) ...[
        const SizedBox(height: 20),
        SoftCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'ارزش غذایی مرجع · هر ۱۰۰ گرم',
                style: TextStyle(fontWeight: FontWeight.w700, height: 1.7),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 14,
                runSpacing: 10,
                children: [
                  Text('انرژی: ${Fmt.kcal(food!.per100.kcal)}'),
                  Text('پروتئین: ${Fmt.grams(food!.per100.protein)}'),
                  Text('چربی: ${Fmt.grams(food!.per100.fat)}'),
                  Text('کربوهیدرات: ${Fmt.grams(food!.per100.carbs)}'),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                food!.confidence.labelFa,
                style: TextStyle(
                  color: AppTheme.secondaryText(context),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ],
    ],
  );
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.icon,
    required this.content,
    required this.emptyNote,
    this.numbered = false,
  });

  final String title;
  final IconData icon;
  final List<String> content;
  final String emptyNote;
  final bool numbered;

  @override
  Widget build(BuildContext context) => SoftCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(icon, color: Theme.of(context).colorScheme.primary, size: 24),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 19,
                  height: 1.6,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (content.isEmpty)
          Text(
            emptyNote,
            style: TextStyle(
              color: AppTheme.secondaryText(context),
              height: 1.9,
            ),
          ),
        for (var index = 0; index < content.length; index++)
          Padding(
            padding: EdgeInsets.only(
              bottom: index == content.length - 1 ? 0 : 14,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (numbered)
                  Container(
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Theme.of(
                        context,
                      ).colorScheme.primary.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      Fmt.n(index + 1),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.primary,
                        fontWeight: FontWeight.w700,
                        height: 1.5,
                      ),
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.only(top: 9),
                    child: Icon(
                      Icons.circle,
                      size: 7,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    content[index],
                    style: const TextStyle(fontSize: 15, height: 1.9),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}
