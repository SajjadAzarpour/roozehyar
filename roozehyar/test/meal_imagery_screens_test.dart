import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/core/format.dart';
import 'package:roozehyar/core/jalali/jalali.dart';
import 'package:roozehyar/core/ui/theme.dart';
import 'package:roozehyar/data/models.dart';
import 'package:roozehyar/data/store.dart';
import 'package:roozehyar/domain/recommendation/recommender.dart';
import 'package:roozehyar/state/app_state.dart';
import 'package:roozehyar/ui/screens/plan_screen.dart';
import 'package:roozehyar/ui/screens/recipes_screen.dart';
import 'package:roozehyar/ui/screens/suggestion_screen.dart';
import 'package:roozehyar/ui/widgets/common.dart';
import 'package:roozehyar/ui/widgets/food_artwork.dart';

Widget _wrap(AppState state, Widget screen, {double scale = 2}) => MaterialApp(
  theme: AppTheme.dark(),
  home: AppScope(state: state, child: screen),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(textScaler: TextScaler.linear(scale), disableAnimations: true),
    child: Directionality(textDirection: TextDirection.rtl, child: child!),
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory temporary;
  late AppState state;

  setUp(() async {
    temporary = Directory.systemTemp.createTempSync('rz_meal_imagery');
    Store.dirOverride = temporary;
    state = await AppState.boot();
  });

  tearDown(() async {
    state.dispose();
    await Store().eraseAll();
    Store.dirOverride = null;
    await temporary.delete(recursive: true);
  });

  Future<void> narrow(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
  }

  UserRecipe seedRecipe({String? image}) {
    final recipe = UserRecipe(
      uid: 'imagery-recipe',
      nameFa: 'دستور خانگی',
      ingredients: [(foodId: 'chelo', grams: 200)],
      finalCookedWeight: 200,
      servings: 2,
      image: image,
    );
    state.data = state.data.copyWith(recipes: [recipe]);
    return recipe;
  }

  testWidgets('featured suggestion uses actual food and supports larger view', (
    tester,
  ) async {
    final suggestions = suggestNextMeal(
      mode: state.data.profile.mode,
      consumedToday: state.todayTotals,
      targets: state.targets,
      db: AppState.foods,
      allergensFa: state.data.profile.allergensFa,
      budget: state.data.profile.budget,
    );
    expect(suggestions, isNotEmpty);
    final featured = suggestions.first;
    await narrow(tester);
    await tester.pumpWidget(_wrap(state, const SuggestionScreen()));
    await tester.pumpAndSettle();

    final artwork = tester.widget<FoodArtwork>(find.byType(FoodArtwork).first);
    expect(artwork.asset, featured.food.image);
    expect(artwork.height, greaterThanOrEqualTo(250));
    expect(find.text(featured.food.nameFa), findsOneWidget);
    expect(
      find.text('برای مقدار پیشنهادی ${Fmt.n(featured.grams.round())} گرم'),
      findsOneWidget,
    );
    await tester.tap(find.byType(FoodArtwork).first);
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsOneWidget);
    await tester.tap(find.byTooltip('بستن تصویر'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('چرا؟ ${featured.reasonFa}').first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('weekly day selection shows dish art without logging a meal', (
    tester,
  ) async {
    await narrow(tester);
    await tester.pumpWidget(_wrap(state, const PlanScreen()));
    await tester.pumpAndSettle();
    final verticalScroll = find
        .byWidgetPredicate(
          (widget) => widget is Scrollable && widget.axis == Axis.vertical,
        )
        .first;
    final saturday = JalaliDate.today().saturdayOfWeek;
    final day = find.byKey(ValueKey('plan-day-${saturday.key}'));
    await tester.scrollUntilVisible(day, 180, scrollable: verticalScroll);
    await tester.pumpAndSettle();
    await tester.tap(day);
    await tester.pumpAndSettle();
    expect(find.text('سفره شنبه'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('ثبت همین وعده').first,
      180,
      scrollable: verticalScroll,
    );
    await tester.pumpAndSettle();
    final dishArt = tester
        .widgetList<FoodArtwork>(find.byType(FoodArtwork))
        .where((artwork) => artwork.asset != 'persian_table_editorial_v1');
    expect(dishArt, isNotEmpty);
    expect(dishArt.every((artwork) => artwork.height >= 180), isTrue);
    expect(state.data.meals, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('recipe without its own image labels real ingredient imagery', (
    tester,
  ) async {
    seedRecipe();
    await narrow(tester);
    await tester.pumpWidget(_wrap(state, const RecipesScreen()));
    await tester.pumpAndSettle();

    expect(find.text('مواد اولیه این دستور'), findsOneWidget);
    final artwork = tester.widget<FoodArtwork>(find.byType(FoodArtwork).first);
    expect(artwork.asset, state.foodById('chelo')!.image);
    expect(artwork.label, state.foodById('chelo')!.nameFa);
    expect(artwork.height, greaterThanOrEqualTo(160));
    await tester.ensureVisible(find.text('ثبت یک پرس'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ثبت یک پرس'));
    await tester.pumpAndSettle();
    expect(find.text('این پرس برای کدام وعده است؟'), findsOneWidget);
    expect(state.data.meals, isEmpty);
    Navigator.of(tester.element(find.byType(BottomSheet))).pop();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('editing a recipe preserves its saved image', (tester) async {
    final recipe = seedRecipe(image: 'ghormeh_sabzi_bowl');
    await tester.pumpWidget(_wrap(state, const RecipesScreen(), scale: 1));
    await tester.pumpAndSettle();
    final artwork = tester.widget<FoodArtwork>(find.byType(FoodArtwork).first);
    expect(artwork.asset, recipe.image);
    expect(artwork.height, greaterThanOrEqualTo(230));
    await tester.tap(find.byTooltip('ویرایش'));
    await tester.pumpAndSettle();
    final save = find.text('ذخیره ویرایش');
    await tester.scrollUntilVisible(
      save,
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      final saved = Completer<void>();
      void didSave() {
        if (!identical(state.data.recipes.single, recipe) &&
            !saved.isCompleted) {
          saved.complete();
        }
      }

      state.addListener(didSave);
      try {
        await tester.tap(save);
        await saved.future;
      } finally {
        state.removeListener(didSave);
      }
    });
    await tester.pumpAndSettle();
    expect(state.data.recipes.single.image, recipe.image);
    final persisted = await tester.runAsync(() => Store().load());
    expect(persisted!.recipes.single.image, recipe.image);
    expect(tester.takeException(), isNull);
  });
}
