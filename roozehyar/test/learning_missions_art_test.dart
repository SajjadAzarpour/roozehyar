import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/core/format.dart';
import 'package:roozehyar/core/ui/theme.dart';
import 'package:roozehyar/data/models.dart';
import 'package:roozehyar/data/store.dart';
import 'package:roozehyar/domain/food/food.dart';
import 'package:roozehyar/domain/gamification/gamification.dart';
import 'package:roozehyar/state/app_state.dart';
import 'package:roozehyar/ui/screens/learning_screen.dart';
import 'package:roozehyar/ui/screens/missions_screen.dart';
import 'package:roozehyar/ui/widgets/common.dart';

Meal _meal() => Meal(
  uid: 'art-meal',
  dateKey: todayKey(),
  type: MealType.lunch,
  items: [
    MealItem(
      uid: 'art-item',
      foodId: 'chelo',
      nameFa: 'چلو',
      grams: 100,
      nutrients: const Nutrients(kcal: 130, protein: 2, fat: 1, carbs: 28),
      confidence: Confidence.high,
    ),
  ],
  loggedAtUtc: DateTime.now().toUtc(),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  late AppState state;
  late List<({String title, String body, String foodHint})> lessons;

  // Asset IO runs on the real clock, before testWidgets enters fake async.
  setUpAll(() async {
    lessons = await loadLessons();
  });

  setUp(() async {
    directory = Directory.systemTemp.createTempSync('rz_learning_missions');
    Store.dirOverride = directory;
    state = await AppState.boot();
  });

  tearDown(() async {
    await Store().eraseAll();
    state.dispose();
    Store.dirOverride = null;
    await directory.delete(recursive: true);
  });

  Future<void> mount(
    WidgetTester tester,
    Widget screen, {
    bool dark = false,
    double scale = 2,
  }) async {
    await tester.binding.setSurfaceSize(const Size(320, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final host = MaterialApp(
      theme: dark ? AppTheme.dark() : AppTheme.light(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(scale),
          disableAnimations: true,
        ),
        child: Directionality(textDirection: TextDirection.rtl, child: child!),
      ),
      home: AppScope(state: state, child: screen),
    );
    // The screen's first FutureBuilder starts asset loading when it mounts.
    // Start that IO on the real clock, then settle the rendered widget tree.
    await tester.runAsync(() async {
      await tester.pumpWidget(host);
      if (screen is LearningScreen) await loadLessons();
    });
    await tester.pumpAndSettle();
  }

  Finder scrollable(String key) => find
      .descendant(
        of: find.byKey(ValueKey(key)),
        matching: find.byType(Scrollable),
      )
      .first;

  for (final dark in [false, true]) {
    testWidgets(
      'illustrated lessons keep original content and reading reward at 2x, dark=$dark',
      (tester) async {
        await mount(tester, const LearningScreen(), dark: dark);
        final scene = find.byWidgetPredicate(
          (widget) =>
              widget is AppImage &&
              widget.name == 'persian_learning_library_v1',
        );
        expect(scene, findsOneWidget);
        expect(tester.getSize(scene).height, greaterThanOrEqualTo(200));
        expect(tester.takeException(), isNull);

        final list = scrollable('learning-list');
        await tester.scrollUntilVisible(
          find.text(lessons.first.title),
          180,
          scrollable: list,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text(lessons.first.title));
        await tester.pumpAndSettle();
        expect(find.text(lessons.first.body), findsOneWidget);
        expect(find.text(lessons.first.foodHint), findsOneWidget);
        expect(tester.takeException(), isNull);

        final readButton = find.byKey(const ValueKey('read-lesson-1'));
        await tester.scrollUntilVisible(readButton, 240, scrollable: list);
        await tester.pumpAndSettle();
        expect(readButton.hitTestable(), findsOneWidget);
        final priorXp = state.xp;
        await tester.runAsync(() async {
          await tester.tap(readButton);
          await Future<void>.delayed(const Duration(milliseconds: 500));
        });
        await tester.pumpAndSettle();
        expect(state.data.lessonsRead, 1);
        expect(state.xp, priorXp + xpRules['lesson_done']!.xp);
        expect(find.text('خوانده شد ✓'), findsOneWidget);
        await tester.tap(readButton);
        await tester.pumpAndSettle();
        expect(state.xp, priorXp + xpRules['lesson_done']!.xp);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'missions show real completion, XP and reward controls at 2x, dark=$dark',
      (tester) async {
        state.data = state.data.copyWith(xp: 320, meals: [_meal()]);
        final completed = state
            .todaysMissions()
            .where((mission) => mission.done)
            .length;
        final total = state.todaysMissions().length;
        await mount(tester, const MissionsScreen(), dark: dark);
        final scene = find.byWidgetPredicate(
          (widget) =>
              widget is AppImage && widget.name == 'persian_progress_path_v1',
        );
        expect(scene, findsOneWidget);
        expect(tester.getSize(scene).height, greaterThanOrEqualTo(200));
        expect(
          find.text('${Fmt.n(completed)} از ${Fmt.n(total)} ماموریت امروز'),
          findsOneWidget,
        );
        expect(find.text('امتیاز تجربه: ${Fmt.n(state.xp)}'), findsOneWidget);
        expect(tester.takeException(), isNull);

        final list = scrollable('missions-list');
        final activate = find.byKey(
          const ValueKey('garden-activate-garden-ornament'),
        );
        await tester.scrollUntilVisible(activate, 240, scrollable: list);
        await tester.pumpAndSettle();
        expect(activate.hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.runAsync(() async {
          await tester.tap(activate);
          await Future<void>.delayed(const Duration(milliseconds: 500));
        });
        await tester.pumpAndSettle();
        expect(state.data.activeGardenThemeId, 'garden-ornament');
        expect(state.xp, 320);
        expect(
          find.byKey(const ValueKey('garden-activate-garden-ornament')),
          findsNothing,
        );
        await tester.scrollUntilVisible(
          find.text('همراهان باغ'),
          240,
          scrollable: list,
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('fully grown garden keeps its progress full at the XP boundary', (
    tester,
  ) async {
    state.data = state.data.copyWith(xp: 750, lessonsRead: 5);
    await mount(tester, const MissionsScreen(), scale: 1);
    final progress = tester.widget<LinearProgressIndicator>(
      find.byKey(const ValueKey('garden-stage-progress')),
    );
    expect(progress.value, 1);
    expect(find.text('باغت به شکوفایی رسیده است'), findsOneWidget);
    expect(find.textContaining('امتیاز تا مرحله بعد'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
