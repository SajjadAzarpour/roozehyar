// Diary improvements: undo delete (XP-neutral), thumbnails, long-name overflow.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/data/models.dart';
import 'package:roozehyar/data/store.dart';
import 'package:roozehyar/domain/food/food.dart';
import 'package:roozehyar/state/app_state.dart';
import 'package:roozehyar/ui/screens/diary_screen.dart';
import 'package:roozehyar/ui/widgets/common.dart';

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
          nutrients: const Nutrients(kcal: 195, protein: 4, fat: 0.5, carbs: 42, fiber: 0.6),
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
  tearDown(() {
    Store.dirOverride = null;
    tmp.deleteSync(recursive: true);
  });

  test('removeMeal returns the meal; restoreMeal is XP-neutral and idempotent', () async {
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
  });

  testWidgets('diary shows thumbnails, wraps long names, and undo restores', (tester) async {
    const longName = 'چلوی خیلی خیلی طولانی با خورشت قورمه‌سبزی جاافتاده و مخلفات سفره ایرانی که نباید سرریز شود';
    await tester.runAsync(() => state.logMeal(_meal('m1', longName)));

    await tester.binding.setSurfaceSize(const Size(320, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      home: AppScope(state: state, child: const DiaryScreen()),
      builder: (context, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
    ));
    await tester.pumpAndSettle();

    expect(
        find.byWidgetPredicate((w) => w is AppImage && w.name == 'food_chelo'),
        findsOneWidget);
    expect(find.text(longName), findsOneWidget);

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
}
