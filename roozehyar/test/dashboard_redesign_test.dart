import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/core/ui/theme.dart';
import 'package:roozehyar/data/models.dart';
import 'package:roozehyar/data/store.dart';
import 'package:roozehyar/domain/fasting/fasting.dart';
import 'package:roozehyar/domain/food/food.dart';
import 'package:roozehyar/state/app_state.dart';
import 'package:roozehyar/ui/screens/home_screen.dart';
import 'package:roozehyar/ui/widgets/common.dart';

Widget _wrap(AppState state, {bool dark = false, double scale = 1}) =>
    MaterialApp(
      theme: dark ? AppTheme.dark() : AppTheme.light(),
      home: AppScope(state: state, child: const HomeScreen()),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(scale),
          disableAnimations: true,
        ),
        child: Directionality(textDirection: TextDirection.rtl, child: child!),
      ),
    );

Meal _meal(double kcal) => Meal(
  uid: 'dashboard-meal',
  dateKey: todayKey(),
  type: MealType.lunch,
  items: [
    MealItem(
      uid: 'dashboard-item',
      foodId: 'chelo',
      nameFa: 'چلو',
      grams: 150,
      nutrients: Nutrients(
        kcal: kcal,
        protein: 45,
        fat: 24,
        carbs: 120,
        fiber: 8,
      ),
      confidence: Confidence.high,
    ),
  ],
  loggedAtUtc: DateTime.now().toUtc(),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory temporary;
  late AppState state;

  setUp(() async {
    temporary = Directory.systemTemp.createTempSync('rz_dashboard');
    Store.dirOverride = temporary;
    state = await AppState.boot();
  });

  tearDown(() async {
    state.dispose();
    await Store().eraseAll();
    Store.dirOverride = null;
    await temporary.delete(recursive: true);
  });

  Future<void> changeWater(
    WidgetTester tester,
    Finder control,
    int expected,
  ) async {
    await tester.runAsync(() async {
      final saved = Completer<void>();
      void listen() {
        if (state.data.waterFor(todayKey()) == expected && !saved.isCompleted) {
          saved.complete();
        }
      }

      state.addListener(listen);
      try {
        await tester.tap(control);
        await saved.future.timeout(const Duration(seconds: 5));
      } finally {
        state.removeListener(listen);
      }
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('water shortcuts save and undo only the latest entry', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    state.data = state.data.copyWith(
      meals: [_meal(1200)],
      water: [WaterEntry(dateKey: todayKey(), ml: 1000)],
    );
    await tester.pumpWidget(_wrap(state));
    await tester.pumpAndSettle();

    final list = find
        .descendant(
          of: find.byKey(const ValueKey('home-list')),
          matching: find.byType(Scrollable),
        )
        .first;
    final add250 = find.byKey(const ValueKey('add-water-250'));
    final add500 = find.byKey(const ValueKey('add-water-500'));
    await tester.scrollUntilVisible(add250, 240, scrollable: list);
    await tester.pumpAndSettle();
    await changeWater(tester, add250, 1250);
    expect(find.text('بازگردانی'), findsOneWidget);
    await changeWater(tester, add500, 1750);
    await changeWater(tester, find.text('بازگردانی'), 1250);

    final persisted = await tester.runAsync(() => Store().load());
    expect(persisted!.waterFor(todayKey()), 1250);
    expect(state.data.meals.single.uid, 'dashboard-meal');
    expect(tester.takeException(), isNull);
  });

  for (final dark in [false, true]) {
    testWidgets('populated dashboard fits 320px at 2x text, dark=$dark', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(320, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      state.data = state.data.copyWith(
        meals: [_meal(12345)],
        activeTimerThemeId: 'timer-emerald',
        water: [WaterEntry(dateKey: todayKey(), ml: 1750)],
        sessions: FastingSession(
          id: 'dashboard-long-clock',
          scheduleId: '16x8',
          targetHours: 16,
          startedAtUtc: state.now.toUtc().subtract(const Duration(hours: 120)),
        ),
      );
      await tester.pumpWidget(_wrap(state, dark: dark, scale: 2));
      await tester.pumpAndSettle();
      final list = find
          .descendant(
            of: find.byKey(const ValueKey('home-list')),
            matching: find.byType(Scrollable),
          )
          .first;
      for (final key in ['energy-summary', 'hydration-card']) {
        await tester.scrollUntilVisible(
          find.byKey(ValueKey(key)),
          240,
          scrollable: list,
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      await tester.scrollUntilVisible(
        find.text('باغ عادت‌های تو'),
        240,
        scrollable: list,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
