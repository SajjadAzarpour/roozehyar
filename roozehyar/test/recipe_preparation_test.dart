import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/core/ui/theme.dart';
import 'package:roozehyar/data/models.dart';
import 'package:roozehyar/data/store.dart';
import 'package:roozehyar/state/app_state.dart';
import 'package:roozehyar/ui/screens/recipes_screen.dart';
import 'package:roozehyar/ui/widgets/common.dart';

UserRecipe _recipe({bool withImage = true}) => UserRecipe(
  uid: 'saved-preparation',
  nameFa: 'چلوی خانگی من',
  ingredients: [(foodId: 'chelo', grams: 200)],
  finalCookedWeight: 200,
  servings: 2,
  image: withImage ? 'food_chelo' : null,
  preparationSteps: ['برنج را بشوی.', 'برنج را دم کن.'],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'saved preparation survives serialization and legacy recipes still load',
    () {
      final data = _recipe().toJson();
      final restored = UserRecipe.fromJson(data);
      expect(restored.preparationSteps, _recipe().preparationSteps);
      expect(restored.ingredients.single.foodId, 'chelo');
      expect(restored.ingredients.single.grams, 200);
      expect(restored.image, 'food_chelo');
      data.remove('preparationSteps');
      expect(UserRecipe.fromJson(data).preparationSteps, isEmpty);
      data['preparationSteps'] = [' مرحله اول ', '', null, 5, 'مرحله دوم'];
      expect(UserRecipe.fromJson(data).preparationSteps, [
        'مرحله اول',
        'مرحله دوم',
      ]);
      data['preparationSteps'] = 'invalid';
      expect(UserRecipe.fromJson(data).preparationSteps, isEmpty);
    },
  );

  testWidgets('recipe editor edits and persists actual numbered preparation', (
    tester,
  ) async {
    final temporary = Directory.systemTemp.createTempSync('rz_recipe_steps');
    Store.dirOverride = temporary;
    final state = (await tester.runAsync(() => AppState.boot()))!;
    state.data = state.data.copyWith(recipes: [_recipe()]);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      state.dispose();
      Store.dirOverride = null;
      await temporary.delete(recursive: true);
    });
    await tester.binding.setSurfaceSize(const Size(320, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(1.5),
            disableAnimations: true,
          ),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: child!,
          ),
        ),
        home: AppScope(state: state, child: const RecipesScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('ویرایش'));
    await tester.pumpAndSettle();
    final steps = find.byKey(const ValueKey('recipe-preparation-steps'));
    await tester.scrollUntilVisible(
      steps,
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(steps).controller!.text,
      'برنج را بشوی.\nبرنج را دم کن.',
    );
    await tester.enterText(
      steps,
      '  برنج را بشوی.  \n\nنمک را اضافه کن.\nبرنج را دم کن.',
    );
    tester.testTextInput.hide();
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    final save = find.text('ذخیره ویرایش');
    await tester.scrollUntilVisible(
      save,
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      final saved = Completer<void>();
      void changed() {
        if (state.data.recipes.single.preparationSteps.length == 3 &&
            !saved.isCompleted) {
          saved.complete();
        }
      }

      state.addListener(changed);
      try {
        await tester.tap(save);
        await saved.future;
      } finally {
        state.removeListener(changed);
      }
    });
    await tester.pumpAndSettle();
    final persisted = await tester.runAsync(() => Store().load());
    expect(persisted!.recipes.single.preparationSteps, [
      'برنج را بشوی.',
      'نمک را اضافه کن.',
      'برنج را دم کن.',
    ]);
    expect(persisted.recipes.single.image, 'food_chelo');
    expect(persisted.recipes.single.ingredients.single.grams, 200);
    expect(tester.takeException(), isNull);
  });

  for (final withImage in [false, true]) {
    testWidgets(
      'custom recipe opens its saved ingredients and steps, image=$withImage',
      (tester) async {
        final temporary = Directory.systemTemp.createTempSync(
          'rz_recipe_details',
        );
        Store.dirOverride = temporary;
        final state = (await tester.runAsync(() => AppState.boot()))!;
        state.data = state.data.copyWith(
          recipes: [_recipe(withImage: withImage)],
        );
        addTearDown(() async {
          await tester.pumpWidget(const SizedBox.shrink());
          state.dispose();
          Store.dirOverride = null;
          await temporary.delete(recursive: true);
        });
        await tester.binding.setSurfaceSize(const Size(320, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.dark(),
            builder: (context, child) =>
                Directionality(textDirection: TextDirection.rtl, child: child!),
            home: AppScope(state: state, child: const RecipesScreen()),
          ),
        );
        await tester.pumpAndSettle();
        final details = find.byKey(
          const ValueKey('recipe-details-saved-preparation'),
        );
        await tester.scrollUntilVisible(
          details,
          180,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(details);
        await tester.pumpAndSettle();
        expect(find.byType(Dialog), findsOneWidget);
        expect(
          find.byType(InteractiveViewer),
          withImage ? findsOneWidget : findsNothing,
        );
        expect(find.text('مواد اولیه'), findsOneWidget);
        expect(find.textContaining('۲۰۰ گرم'), findsWidgets);
        final lastStep = find.text('برنج را دم کن.');
        await tester.scrollUntilVisible(
          lastStep,
          120,
          scrollable: find
              .descendant(
                of: find.byKey(const ValueKey('food-detail-scroll')),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.pumpAndSettle();
        expect(lastStep.hitTestable(), findsOneWidget);
        expect(find.text('برنج را بشوی.'), findsOneWidget);
        await tester.tap(find.byTooltip('بستن تصویر'));
        await tester.pumpAndSettle();
        expect(find.byType(Dialog), findsNothing);
        expect(
          state.data.recipes.single.preparationSteps,
          _recipe().preparationSteps,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
}
