// Illustrated diary: enlarged artwork, long names, preview and undo deletion.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/core/ui/theme.dart';
import 'package:roozehyar/data/models.dart';
import 'package:roozehyar/data/store.dart';
import 'package:roozehyar/domain/food/food.dart';
import 'package:roozehyar/state/app_state.dart';
import 'package:roozehyar/ui/screens/diary_screen.dart';
import 'package:roozehyar/ui/widgets/common.dart';
import 'package:roozehyar/ui/widgets/food_artwork.dart';

Meal _meal(String uid, String nameFa) => Meal(
  uid: uid,
  dateKey: todayKey(),
  type: MealType.lunch,
  items: [
    MealItem(
      uid: 'i-$uid',
      foodId: 'chelo',
      nameFa: nameFa,
      grams: 150,
      nutrients: const Nutrients(
        kcal: 195,
        protein: 4,
        fat: 0.5,
        carbs: 42,
        fiber: 0.6,
      ),
      confidence: Confidence.high,
    ),
  ],
  loggedAtUtc: DateTime.now().toUtc(),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  late AppState state;

  // Boot on the real clock: dart:io futures never complete under
  // pumpWidget's fake-async zone (same reason photo_flow boots in setUp).
  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('rz_diary');
    Store.dirOverride = tmp;
    state = await AppState.boot();
  });
  tearDown(() async {
    await Store().eraseAll();
    state.dispose();
    Store.dirOverride = null;
    await tmp.delete(recursive: true);
  });

  test(
    'removeMeal returns the meal; restoreMeal is XP-neutral and idempotent',
    () async {
      await state.logMeal(_meal('m1', 'چلو'));
      final xpAfterLog = state.data.xp;
      final removed = await state.removeMeal('m1');
      expect(removed, isNotNull);
      expect(removed!.uid, 'm1');
      expect(state.data.mealsFor(todayKey()), isEmpty);

      await state.restoreMeal(removed);
      expect(state.data.mealsFor(todayKey()).length, 1);
      expect(state.data.xp, xpAfterLog);

      await state.restoreMeal(removed);
      expect(state.data.mealsFor(todayKey()).length, 1);
      expect(await state.removeMeal('missing'), isNull);
    },
  );

  testWidgets('diary shows large dishes, wraps long names, and undo restores', (
    tester,
  ) async {
    const longName =
        'چلوی خیلی خیلی طولانی با خورشت قورمه‌سبزی جاافتاده و مخلفات سفره ایرانی که نباید سرریز شود';
    await tester.runAsync(() => state.logMeal(_meal('m1', longName)));

    await tester.binding.setSurfaceSize(const Size(320, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: AppScope(state: state, child: const DiaryScreen()),
        builder: (context, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
      ),
    );
    await tester.pumpAndSettle();

    final mealCard = find.byKey(const ValueKey('meal-m1'));
    // The actual logged dish should receive a generous, uncropped stage.
    expect(
      find.descendant(
        of: mealCard,
        matching: find.byWidgetPredicate(
          (w) =>
              w is FoodArtwork &&
              w.asset == 'food_chelo' &&
              w.label == longName &&
              w.height >= 150,
        ),
      ),
      findsOneWidget,
    );
    expect(find.text(longName), findsOneWidget);

    final artwork = find.descendant(
      of: mealCard,
      matching: find.byType(FoodArtwork),
    );
    await tester.ensureVisible(artwork);
    await tester.pumpAndSettle();
    expect(artwork.hitTestable(), findsOneWidget);
    await tester.tap(artwork);
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsOneWidget);
    await tester.tap(find.byTooltip('بستن تصویر'));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsNothing);

    await tester.ensureVisible(find.byTooltip('حذف وعده'));
    await tester.pumpAndSettle();

    // NB: fixed pump() steps, not pumpAndSettle — inside runAsync the real
    // clock runs, so pumpAndSettle would wait out the 4 s snackbar until it
    // auto-dismisses before the expectations below can see it.
    // pump() alone doesn't yield real time for the disk IO backing
    // removeMeal/restoreMeal, hence the explicit real delays.
    await tester.runAsync(() async {
      await tester.tap(find.byTooltip('حذف وعده'));
      await Future<void>.delayed(const Duration(milliseconds: 500));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    });
    expect(find.textContaining('حذف شد'), findsOneWidget);
    expect(find.text('بازگردانی'), findsOneWidget);
    expect(find.text(longName), findsNothing);

    await tester.runAsync(() async {
      await tester.tap(find.text('بازگردانی'));
      await Future<void>.delayed(const Duration(milliseconds: 500));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    });
    expect(find.text(longName), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final dark in [false, true]) {
    testWidgets(
      'illustrated diary fits 320px and large Persian text, dark=$dark',
      (tester) async {
        const name = 'چلو و خورش خانگی با سبزیجات تازه و مخلفات سفره ایرانی';
        state.data = state.data.copyWith(meals: [_meal('large', name)]);
        await tester.binding.setSurfaceSize(const Size(320, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(
          MaterialApp(
            theme: dark ? AppTheme.dark() : AppTheme.light(),
            home: AppScope(state: state, child: const DiaryScreen()),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(2)),
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: child!,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final scrollable = find
            .descendant(
              of: find.byKey(const ValueKey('diary-list')),
              matching: find.byType(Scrollable),
            )
            .first;
        await tester.scrollUntilVisible(
          find.text(name),
          180,
          scrollable: scrollable,
        );
        await tester.pumpAndSettle();
        expect(find.text(name).hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(find.byTooltip('ویرایش وعده'));
        await tester.pumpAndSettle();
        expect(find.byTooltip('ویرایش وعده').hitTestable(), findsOneWidget);
        expect(find.byTooltip('حذف وعده').hitTestable(), findsOneWidget);
      },
    );
  }
}
