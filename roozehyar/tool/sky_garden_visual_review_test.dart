/// Opt-in rendering of actual Flutter surfaces. Fixtures exist only in this test.
/// Run with FASTINO_VISUAL_OUTPUT set to a dedicated screenshot directory.
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/core/jalali/jalali.dart';
import 'package:roozehyar/core/ui/theme.dart';
import 'package:roozehyar/data/growth_data.dart';
import 'package:roozehyar/data/models.dart';
import 'package:roozehyar/data/store.dart';
import 'package:roozehyar/domain/fasting/fasting.dart';
import 'package:roozehyar/domain/food/food.dart';
import 'package:roozehyar/domain/gamification/growth_journey.dart';
import 'package:roozehyar/domain/nutrition/nutrition_engine.dart';
import 'package:roozehyar/state/app_state.dart';
import 'package:roozehyar/ui/screens/growth_journey_screen.dart';
import 'package:roozehyar/ui/screens/profile_screen.dart';
import 'package:roozehyar/ui/widgets/common.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final output = Platform.environment['FASTINO_VISUAL_OUTPUT'];
  final skip = output == null || output.trim().isEmpty;
  final captureKey = GlobalKey();
  late Directory temp;
  late AppState state;

  setUpAll(() async {
    if (skip) return;
    final fonts = FontLoader('Vazirmatn')
      ..addFont(rootBundle.load('assets/fonts/Vazirmatn-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Vazirmatn-Medium.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Vazirmatn-Bold.ttf'));
    await fonts.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
    await Directory(output).create(recursive: true);
  });
  setUp(() async {
    temp = await Directory.systemTemp.createTemp('fastino_visual_review_');
    Store.dirOverride = temp;
    state = await AppState.boot();
  });
  tearDown(() async {
    state.dispose();
    Store.dirOverride = null;
    if (temp.absolute.path.startsWith(Directory.systemTemp.absolute.path)) {
      await temp.delete(recursive: true);
    }
  });

  void fixture({int level = 23}) {
    final today = JalaliDate.today();
    final xp = GrowthJourney.xpThreshold(level) + (level < 110 ? 18 : 0);
    final avatar = level == 110 ? 'simurgh' : 'emerald_bird';
    final growth = GrowthData(
      displayName: 'سارا',
      activeAvatarId: avatar,
    ).reconcileXp(xp);
    state.data = state.data.copyWith(
      onboarded: true,
      xp: xp,
      growth: growth,
      lessonsRead: 4,
      profile: state.data.profile.copyWith(
        body: const BodyProfile(
          age: 29,
          sex: Sex.female,
          heightCm: 168,
          weightKg: 71,
          targetWeightKg: 68,
          activity: ActivityLevel.moderate,
        ),
      ),
      meals: [
        for (var day = 0; day < 12; day++)
          Meal(
            uid: 'fixture-meal-$day',
            dateKey: today.addDays(-day * 2).key,
            type: MealType.lunch,
            loggedAtUtc: DateTime.now().toUtc().subtract(
              Duration(days: day * 2),
            ),
            items: [
              MealItem(
                uid: 'fixture-item-$day',
                foodId: 'fixture-food',
                nameFa: day.isEven ? 'مرغ و سالاد تازه' : 'خوراک سبزیجات',
                grams: 250,
                nutrients: Nutrients(
                  kcal: 1600 + (day % 4) * 80,
                  protein: 85 + day.toDouble(),
                  fat: 55,
                  carbs: 160,
                  fiber: 24,
                ),
                confidence: Confidence.estimated,
              ),
            ],
          ),
      ],
      history: [
        for (var day = 0; day < 8; day++)
          FastHistory(
            sessionId: 'fixture-fast-$day',
            dateKey: today.addDays(-day * 3).key,
            targetHours: 12,
            actualHours: day == 3 ? 8 : 12,
            completed: day != 3,
          ),
      ],
      water: [
        for (var day = 0; day < 15; day++)
          WaterEntry(
            dateKey: today.addDays(-day).key,
            ml: 1800 + day % 4 * 250,
          ),
      ],
      weights: [
        for (var day = 0; day < 5; day++)
          WeightEntry(dateKey: today.addDays(-day * 6).key, kg: 71 + day * .4),
      ],
      measurements: [
        BodyMeasurement(
          dateKey: today.key,
          waistCm: 81,
          hipCm: 97,
          armCm: 28,
          neckCm: 33,
        ),
        BodyMeasurement(
          dateKey: today.addDays(-20).key,
          waistCm: 83,
          hipCm: 98,
        ),
      ],
      wellbeing: [
        for (var day = 0; day < 10; day++)
          WellbeingEntry(
            dateKey: today.addDays(-day * 2).key,
            hunger: 3,
            energy: 3 + day % 3,
            mood: 3 + day % 2,
            sleepQuality: 4,
          ),
      ],
    );
  }

  Future<void> surface(
    WidgetTester tester,
    Size size,
    Widget screen, {
    bool dark = false,
  }) async {
    await tester.binding.setSurfaceSize(size);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(
      RepaintBoundary(
        key: captureKey,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: dark ? AppTheme.dark() : AppTheme.light(),
          home: AppScope(state: state, child: screen),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.noScaling,
              disableAnimations: true,
            ),
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: child!,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  Future<void> capture(WidgetTester tester, String name) async {
    await tester.pump();
    final boundary =
        captureKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final bitmap = await boundary.toImage(pixelRatio: 2);
      try {
        final bytes = await bitmap.toByteData(format: ui.ImageByteFormat.png);
        expect(bytes, isNotNull);
        await File(
          '$output${Platform.pathSeparator}$name.png',
        ).writeAsBytes(bytes!.buffer.asUint8List());
      } finally {
        bitmap.dispose();
      }
    });
    expect(tester.takeException(), isNull);
  }

  for (final size in [const Size(360, 800), const Size(412, 915)]) {
    final suffix = '${size.width.toInt()}x${size.height.toInt()}';
    testWidgets('render actual sky garden and profile $suffix', (tester) async {
      addTearDown(() async {
        await tester.binding.setSurfaceSize(null);
        tester.view.resetDevicePixelRatio();
      });
      fixture();
      await surface(tester, size, const ProfileScreen());
      await capture(tester, 'profile_top_$suffix');
      final scroll = find
          .descendant(
            of: find.byKey(const ValueKey('profile-scroll')),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('profile-nutrition-average')),
        400,
        scrollable: scroll,
        maxScrolls: 30,
      );
      await tester.pumpAndSettle();
      await capture(tester, 'profile_nutrition_$suffix');
      await tester.pumpWidget(const SizedBox.shrink());
      await surface(tester, size, const ProfileScreen(), dark: true);
      await capture(tester, 'profile_dark_top_$suffix');
      await tester.pumpWidget(const SizedBox.shrink());
      await surface(tester, size, const GrowthJourneyScreen());
      await capture(tester, 'growth_top_$suffix');
      final growthScroll = tester.state<ScrollableState>(
        find
            .descendant(
              of: find.byKey(const ValueKey('sky-garden-scroll')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      growthScroll.position.jumpTo(290);
      await tester.pumpAndSettle();
      await capture(tester, 'growth_map_$suffix');
      await tester.pumpWidget(const SizedBox.shrink());
      fixture(level: 110);
      await surface(tester, size, const GrowthJourneyScreen());
      final lifeScroll = tester.state<ScrollableState>(
        find
            .descendant(
              of: find.byKey(const ValueKey('sky-garden-scroll')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      lifeScroll.position.jumpTo(310);
      await tester.pumpAndSettle();
      await capture(tester, 'growth_110_life_$suffix');
    }, skip: skip);
  }
}
