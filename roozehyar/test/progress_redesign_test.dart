import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/core/format.dart';
import 'package:roozehyar/core/jalali/jalali.dart';
import 'package:roozehyar/core/ui/theme.dart';
import 'package:roozehyar/data/models.dart';
import 'package:roozehyar/data/store.dart';
import 'package:roozehyar/domain/food/food.dart';
import 'package:roozehyar/state/app_state.dart';
import 'package:roozehyar/ui/screens/progress_screen.dart';
import 'package:roozehyar/ui/widgets/common.dart';

Widget _wrap(AppState state, {bool dark = false, double textScale = 1}) =>
    MaterialApp(
      theme: dark ? AppTheme.dark() : AppTheme.light(),
      home: AppScope(state: state, child: const ProgressScreen()),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
          disableAnimations: true,
        ),
        child: Directionality(textDirection: TextDirection.rtl, child: child!),
      ),
    );

Meal _meal(String uid, JalaliDate day) => Meal(
  uid: uid,
  dateKey: day.key,
  type: MealType.lunch,
  items: [
    MealItem(
      uid: '$uid-item',
      foodId: 'salad',
      nameFa: 'سالاد روزانه',
      grams: 100,
      nutrients: Nutrients.zero,
      confidence: Confidence.high,
    ),
  ],
  loggedAtUtc: DateTime.now().toUtc(),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory temp;
  late AppState state;

  setUp(() async {
    temp = Directory.systemTemp.createTempSync('rz_progress_redesign');
    Store.dirOverride = temp;
    state = await AppState.boot();
  });
  tearDown(() async {
    await Store().eraseAll();
    state.dispose();
    Store.dirOverride = null;
    await temp.delete(recursive: true);
  });

  testWidgets('recent activity counts actual days and ignores outside dates', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final today = JalaliDate.today();
    state.data = state.data.copyWith(
      meals: [
        _meal('today-a', today),
        _meal('today-b', today),
        _meal('boundary', today.addDays(-6)),
        _meal('older', today.addDays(-7)),
        _meal('future', today.addDays(1)),
      ],
    );
    await tester.pumpWidget(_wrap(state));
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('activity-active-days')))
          .data,
      '${Fmt.n(2)} از ${Fmt.n(7)} روز',
    );
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('activity-meal-count')))
          .data,
      startsWith('${Fmt.n(3)} وعده ثبت‌شده'),
    );
    for (var offset = -6; offset <= 0; offset++) {
      final day = today.addDays(offset);
      expect(find.byKey(ValueKey('activity-${day.key}')), findsOneWidget);
    }
    expect(
      find.byKey(ValueKey('activity-${today.addDays(-7).key}')),
      findsNothing,
    );
    await tester.tap(find.byKey(ValueKey('activity-${today.key}')));
    await tester.pumpAndSettle();
    expect(find.text(today.longFa), findsOneWidget);
    expect(find.text('${Fmt.n(2)} وعده ثبت‌شده'), findsOneWidget);
    expect(find.text('سالاد روزانه'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('empty large-text RTL activity remains usable in dark mode', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_wrap(state, dark: true, textScale: 2));
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('activity-active-days')))
          .data,
      '${Fmt.n(0)} از ${Fmt.n(7)} روز',
    );
    final today = find.byKey(ValueKey('activity-${JalaliDate.today().key}'));
    await tester.ensureVisible(today);
    await tester.pumpAndSettle();
    await tester.tap(today);
    await tester.pumpAndSettle();
    expect(find.text('در این روز غذایی ثبت نشده.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
