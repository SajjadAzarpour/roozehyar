import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/core/ui/theme.dart';
import 'package:roozehyar/data/food_catalogue_ids.dart';
import 'package:roozehyar/data/food_db.dart';
import 'package:roozehyar/data/food_recipes.dart';
import 'package:roozehyar/data/food_shards.dart';
import 'package:roozehyar/data/models.dart';
import 'package:roozehyar/domain/food/food.dart';
import 'package:roozehyar/ui/widgets/food_artwork.dart';

Food _food(String id) => bundledFoods.firstWhere((food) => food.id == id);

Widget _host(Widget child, {bool dark = false, double scale = 1}) =>
    MaterialApp(
      theme: dark ? AppTheme.dark() : AppTheme.light(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(scale),
          disableAnimations: true,
        ),
        child: Directionality(textDirection: TextDirection.rtl, child: child!),
      ),
      home: Scaffold(body: Center(child: child)),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('shared egg imagery never shares the omelet recipe', () {
    final egg = _food('tokhm-morgh');
    final omelet = _food('omelet-sabzi');
    expect(egg.image, omelet.image);
    expect(preparationForFood(egg).summary, contains('آب‌پز'));
    expect(
      preparationForFood(egg).ingredients,
      isNot(contains(contains('گوجه'))),
    );
    expect(preparationForFood(omelet).ingredients.join(' '), contains('گوجه'));
    expect(bundledFoodWithExactName(egg.nameFa)?.id, egg.id);
    expect(bundledFoodWithExactName('غذای خانوادگی'), isNull);
  });

  test(
    'all offline mixed dishes have identity-specific recipe or explicit unavailable notes',
    () async {
      final shards = await loadFoodShards();
      expect(shards.length, greaterThan(150));
      expect(shards.map((food) => food.id).toSet(), shardFoodIds);
      final foods = [...bundledFoods, ...shards];
      expect(foods.length, greaterThanOrEqualTo(300));
      const unavailableIds = {
        'ash-shir',
        'polo-morvarid',
        'ash-yalancha',
        'sabzijat-bokhari',
      };
      final mixed = foods.where((food) => food.isMixedDish).toList();
      expect(mixed.length, greaterThan(75));
      for (final food in mixed) {
        final details = preparationForFood(food);
        if (unavailableIds.contains(food.id)) {
          expect(details.ingredientsNote, isNotEmpty, reason: food.id);
          expect(details.stepsNote, isNotEmpty, reason: food.id);
        } else {
          expect(details.ingredients, isNotEmpty, reason: food.id);
          expect(
            details.steps.length,
            greaterThanOrEqualTo(2),
            reason: food.id,
          );
        }
      }
      for (final id in [
        'nan-sangak',
        'ghormeh-sabzi',
        'joojeh-kabab',
        'chelo',
        'keto-egg-avocado',
        'masto-khiar',
      ]) {
        final details = preparationForFood(_food(id));
        expect(details.ingredients, isNotEmpty, reason: id);
        expect(details.steps, isNotEmpty, reason: id);
      }
    },
  );

  test(
    'single ingredients, packaged products, and custom foods remain honest',
    () {
      final apple = preparationForFood(_food('seeb'));
      expect(apple.ingredients, ['سیب']);
      expect(apple.steps, isNotEmpty);
      final chips = preparationForFood(_food('chips'));
      expect(chips.ingredients, isEmpty);
      expect(chips.steps, isEmpty);
      expect(chips.ingredientsNote, contains('بسته‌بندی'));
      const custom = Food(
        id: 'user:homemade',
        nameFa: 'قورمه‌سبزی',
        image: 'ghormeh_sabzi_bowl',
        group: FoodGroup.stew,
        isMixedDish: true,
        per100: Nutrients.zero,
      );
      final customDetails = preparationForFood(custom);
      expect(customDetails.ingredients, isEmpty);
      expect(customDetails.steps, isEmpty);
      expect(customDetails.ingredientsNote, contains('شخصی'));
    },
  );

  test(
    'saved recipe displays every real ingredient quantity and saved step',
    () {
      final recipe = UserRecipe(
        uid: 'saved',
        nameFa: 'املت من',
        ingredients: [
          (foodId: 'tokhm-morgh', grams: 100),
          (foodId: 'deleted', grams: 30),
        ],
        finalCookedWeight: 110,
        servings: 2,
        preparationSteps: ['تخم‌مرغ را هم بزن.', 'روی حرارت ملایم بپز.'],
      );
      final details = FoodPreparation.fromUserRecipe(
        recipe,
        (id) => id == 'tokhm-morgh' ? _food(id) : null,
      );
      expect(details.ingredients, [
        'تخم‌مرغ — ۱۰۰ گرم',
        'ماده اولیه حذف‌شده — ۳۰ گرم',
      ]);
      expect(details.steps, recipe.preparationSteps);
      expect(details.summary, contains('۲ پرس'));
      final emptySteps = FoodPreparation.fromUserRecipe(
        UserRecipe(
          uid: 'old',
          nameFa: 'قدیمی',
          ingredients: [],
          finalCookedWeight: 100,
          servings: 1,
        ),
        (_) => null,
      );
      expect(emptySteps.steps, isEmpty);
      expect(emptySteps.stepsNote, contains('ویرایش'));
    },
  );

  for (final dark in [false, true]) {
    testWidgets(
      'food image opens ingredients and readable steps with large RTL text, dark=$dark',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(320, 700));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final food = _food('ghormeh-sabzi');
        final details = preparationForFood(food);
        await tester.pumpWidget(
          _host(
            FoodArtwork(asset: food.image, label: food.nameFa, food: food),
            dark: dark,
            scale: 2,
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byType(FoodArtwork));
        await tester.pumpAndSettle();
        expect(find.byType(InteractiveViewer), findsOneWidget);
        expect(find.text('مواد اولیه'), findsOneWidget);
        expect(find.text('دستور تهیه'), findsOneWidget);
        expect(find.text(details.ingredients.first), findsOneWidget);
        expect(find.text(details.steps.last), findsOneWidget);
        await tester.ensureVisible(find.text(details.steps.last));
        await tester.pumpAndSettle();
        expect(find.text(details.steps.last).hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(find.byTooltip('بستن تصویر'));
        await tester.pumpAndSettle();
        expect(find.byType(InteractiveViewer), findsNothing);
      },
    );
  }

  testWidgets('explicit saved recipe without image opens real content', (
    tester,
  ) async {
    const details = FoodPreparation(
      ingredients: ['بادام — ۳۰ گرم'],
      steps: ['بادام را خرد کن.'],
    );
    await tester.pumpWidget(
      _host(
        const FoodArtwork(
          asset: null,
          label: 'دستور بدون عکس',
          preparation: details,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FoodArtwork));
    await tester.pumpAndSettle();
    expect(find.text('تصویر این دستور هنوز ثبت نشده است.'), findsOneWidget);
    expect(find.text('بادام — ۳۰ گرم'), findsOneWidget);
    expect(find.text('بادام را خرد کن.'), findsOneWidget);
    expect(find.byType(InteractiveViewer), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
