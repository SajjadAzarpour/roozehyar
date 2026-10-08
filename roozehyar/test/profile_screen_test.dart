import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/core/format.dart';
import 'package:roozehyar/core/jalali/jalali.dart';
import 'package:roozehyar/core/ui/theme.dart';
import 'package:roozehyar/data/growth_data.dart';
import 'package:roozehyar/data/models.dart';
import 'package:roozehyar/data/store.dart';
import 'package:roozehyar/domain/food/food.dart';
import 'package:roozehyar/state/app_state.dart';
import 'package:roozehyar/ui/screens/profile_screen.dart';
import 'package:roozehyar/ui/widgets/common.dart';

Widget _wrap(AppState state, {double textScale = 1, bool dark = false}) =>
    MaterialApp(
      theme: dark ? AppTheme.dark() : AppTheme.light(),
      home: AppScope(state: state, child: const ProfileScreen()),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
          disableAnimations: true,
        ),
        child: Directionality(textDirection: TextDirection.rtl, child: child!),
      ),
    );

Meal _meal(String id, JalaliDate day, double kcal) => Meal(
  uid: id,
  dateKey: day.key,
  type: MealType.lunch,
  items: [
    MealItem(
      uid: '$id-item',
      foodId: 'rice',
      nameFa: 'برنج',
      grams: 100,
      nutrients: Nutrients(kcal: kcal, protein: 10, fat: 2, carbs: 20),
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
    temp = Directory.systemTemp.createTempSync('fastino_profile');
    Store.dirOverride = temp;
    state = await AppState.boot();
  });
  tearDown(() async {
    state.dispose();
    Store.dirOverride = null;
    await temp.delete(recursive: true);
  });

  Future<void> reveal(WidgetTester tester, String key) async {
    await tester.scrollUntilVisible(
      find.byKey(ValueKey(key)),
      450,
      scrollable: find
          .descendant(
            of: find.byKey(const ValueKey('profile-scroll')),
            matching: find.byType(Scrollable),
          )
          .first,
      maxScrolls: 50,
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'profile name editing persists and locked avatar cannot be selected',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(_wrap(state));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('profile-edit-name')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), 'سارا');
      await tester.tap(find.text('ذخیره'));
      await tester.pumpAndSettle();
      // AppState notifies after its real file write finishes, outside fake time.
      for (
        var attempt = 0;
        attempt < 40 && find.text('سارا').evaluate().isEmpty;
        attempt++
      ) {
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        });
        await tester.pump(const Duration(milliseconds: 20));
      }
      await tester.pumpAndSettle();
      expect(state.growth.displayName, 'سارا');
      expect(find.text('سارا'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('profile-select-avatar')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('profile-avatar-spring_bird')),
      );
      await tester.pumpAndSettle();
      expect(state.growth.activeAvatarId, 'sprout');
      expect(find.textContaining('در سطح'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ranges change actual calorie mean and missing records stay unknown',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final today = JalaliDate.today();
      state.data = state.data.copyWith(
        meals: [
          _meal('today', today, 1000),
          _meal('older', today.addDays(-10), 2000),
        ],
      );
      await tester.pumpWidget(_wrap(state));
      await tester.pumpAndSettle();
      await reveal(tester, 'profile-nutrition-average');
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey('profile-nutrition-average')),
            )
            .data,
        contains(Fmt.num('1500')),
      );
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('profile-range-7')),
        -450,
        scrollable: find
            .descendant(
              of: find.byKey(const ValueKey('profile-scroll')),
              matching: find.byType(Scrollable),
            )
            .first,
        maxScrolls: 30,
      );
      await tester.tap(find.byKey(const ValueKey('profile-range-7')));
      await tester.pumpAndSettle();
      await reveal(tester, 'profile-nutrition-average');
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey('profile-nutrition-average')),
            )
            .data,
        contains(Fmt.num('1000')),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('timeline shows real level events with unknown legacy time', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    state.data = state.data.copyWith(
      growth: GrowthData(
        events: [
          GrowthEvent(
            id: 'old-level',
            kind: 'level',
            dateKey: JalaliDate.today().key,
            titleFa: 'سطح قدیمی من',
          ),
        ],
      ),
    );
    await tester.pumpWidget(_wrap(state));
    await tester.pumpAndSettle();
    await reveal(tester, 'profile-tab-timeline');
    await tester.tap(find.byKey(const ValueKey('profile-tab-timeline')));
    await tester.pumpAndSettle();
    await tester.drag(
      find.byKey(const ValueKey('profile-scroll')),
      const Offset(0, -300),
    );
    await tester.pumpAndSettle();
    expect(find.text('سطح قدیمی من'), findsOneWidget);
    expect(find.text('ساعت ثبت نشده'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    '320 pixel RTL large text empty profile, calendar and collection stay usable',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(_wrap(state, textScale: 2, dark: true));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final todayKey = 'profile-calendar-${JalaliDate.today().key}';
      await reveal(tester, todayKey);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(ValueKey(todayKey)));
      await tester.pumpAndSettle();
      expect(find.text('برای این روز چیزی ثبت نشده است.'), findsOneWidget);
      expect(tester.takeException(), isNull);
      Navigator.of(
        tester.element(find.text('برای این روز چیزی ثبت نشده است.')),
      ).pop();
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('profile-tab-collection')),
        -500,
        scrollable: find
            .descendant(
              of: find.byKey(const ValueKey('profile-scroll')),
              matching: find.byType(Scrollable),
            )
            .first,
        maxScrolls: 50,
      );
      await tester.tap(find.byKey(const ValueKey('profile-tab-collection')));
      await tester.pumpAndSettle();
      await reveal(tester, 'profile-avatar-simurgh');
      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const ValueKey('profile-avatar-simurgh')),
        findsOneWidget,
      );
    },
  );
}
