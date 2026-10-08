// Photo recognition flow through the real AddMealScreen UI (§5.8):
// candidate confirm → portion sheet → draft, and low-confidence → search.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/data/food_db.dart';
import 'package:roozehyar/data/models.dart';
import 'package:roozehyar/data/store.dart';
import 'package:roozehyar/domain/food/food.dart';
import 'package:roozehyar/domain/vision/food_classifier.dart';
import 'package:roozehyar/state/app_state.dart';
import 'package:roozehyar/ui/screens/add_meal_screen.dart';
import 'package:roozehyar/ui/screens/missions_screen.dart';
import 'package:roozehyar/ui/screens/progress_screen.dart';
import 'package:roozehyar/ui/widgets/common.dart';
import 'package:roozehyar/ui/widgets/garden_stage_artwork.dart';

class _StubClassifier implements FoodClassifier {
  _StubClassifier(this.result);
  final ClassificationResult result;

  @override
  bool get isModelBacked => true;

  @override
  Future<ClassificationResult> classify(Uint8List imageBytes) async => result;
}

Widget wrap(AppState state) => MaterialApp(
  home: AppScope(state: state, child: const AddMealScreen()),
  builder: (context, child) =>
      Directionality(textDirection: TextDirection.rtl, child: child!),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  late AppState state;
  late FoodClassifier prevClassifier;
  late PhotoAcquirer prevAcquirer;

  final target = bundledFoods.firstWhere((f) => f.id == 'ghormeh-sabzi');
  final alt = bundledFoods.firstWhere(
    (f) => f.group == FoodGroup.kebab && f.id != target.id,
  );

  setUp(() async {
    // Boot outside the fake-async testWidgets zone: dart:io Futures never
    // complete under pumpWidget's clock.
    tmp = Directory.systemTemp.createTempSync('rz_photo');
    Store.dirOverride = tmp;
    prevClassifier = FoodClassifier.instance;
    prevAcquirer = photoAcquirer;
    FoodClassifierDataSource.foods = () => AppState.foods;
    state = await AppState.boot();
  });
  tearDown(() async {
    await Store().eraseAll();
    state.dispose();
    photoAcquirer = prevAcquirer;
    FoodClassifier.instance = prevClassifier;
    Store.dirOverride = null;
    await tmp.delete(recursive: true);
  });

  testWidgets(
    'add-meal artwork keeps accessible actions on a narrow RTL screen',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(wrap(state));
      await tester.pumpAndSettle();

      for (final name in [
        'barcode_scanner_yogurt_cup',
        'photo_food_recognition_camera',
        'voice_microphone_herbs',
      ]) {
        expect(
          find.byWidgetPredicate((w) => w is AppImage && w.name == name),
          findsOneWidget,
        );
      }
      expect(find.byTooltip('بارکد'), findsOneWidget);
      expect(find.byTooltip('عکس غذا'), findsOneWidget);
      expect(find.text('اسکن بارکد'), findsOneWidget);
      expect(find.text('عکس غذا'), findsOneWidget);
      for (final key in ['add-meal-barcode-action', 'add-meal-photo-action']) {
        final action = find.byKey(ValueKey(key));
        expect(tester.getSize(action).height, greaterThanOrEqualTo(100));
        final tap = find.descendant(of: action, matching: find.byType(InkWell));
        expect(tester.widget<InkWell>(tap).onTap, isNotNull);
      }
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('missing artwork retains its Material fallback and bounds', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Center(
          child: AppImage(
            'missing_test_artwork',
            height: 32,
            width: 32,
            fallback: Icon(Icons.water_drop_outlined),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.water_drop_outlined), findsOneWidget);
    expect(tester.getSize(find.byType(AppImage)), const Size(32, 32));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'mission artwork preserves completion and mirrored RTL ornaments',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: Column(
                children: [
                  MissionMarker(id: 'log_one', done: true),
                  MissionMarker(id: 'water', done: false),
                  MissionMarker(id: 'fast_plan', done: false),
                  WalkingHabitHint(),
                  DecorDivider(label: 'ماموریت امروز'),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      for (final name in [
        'mission_checkin_bell',
        'mission_water_drop',
        'mission_walk_foot',
      ]) {
        expect(
          find.byWidgetPredicate((w) => w is AppImage && w.name == name),
          findsOneWidget,
        );
      }
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
      expect(find.byIcon(Icons.circle_outlined), findsOneWidget);
      final ornaments = find.byWidgetPredicate(
        (w) => w is AppImage && w.name == 'garden_ornament_corner_pair',
      );
      expect(ornaments, findsNWidgets(2));
      final transforms = tester.widgetList<Transform>(
        find.descendant(
          of: find.byType(DecorDivider),
          matching: find.byType(Transform),
        ),
      );
      expect(transforms.map((w) => w.transform.entry(0, 0)).toList(), [
        -1.0,
        1.0,
      ]);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('garden artwork retains the current stage and six growth tiles', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: AppScope(state: state, child: const MissionsScreen()),
        builder: (context, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byWidgetPredicate(
        (w) => w is AppImage && w.name == 'missions_garden_steps',
      ),
      findsOneWidget,
    );
    for (var stage = 0; stage < 6; stage++) {
      expect(
        find.byWidgetPredicate(
          (w) => w is GardenStageArtwork && w.stage == stage,
        ),
        findsNWidgets(stage == state.gardenStage ? 2 : 1),
      );
    }
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is LinearProgressIndicator && w.value == (state.xp % 150) / 150,
      ),
      findsWidgets,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('progress scene retains the weight chart and recorded weights', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    state.data = state.data.copyWith(
      weights: const [
        WeightEntry(dateKey: '2026-09-15', kg: 80),
        WeightEntry(dateKey: '2026-09-16', kg: 79.5),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: AppScope(state: state, child: const ProgressScreen()),
        builder: (context, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byWidgetPredicate(
        (w) => w is AppImage && w.name == 'persian_progress_path_v1',
      ),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.text('وزن (۳۰ ثبت اخیر)'),
      180,
      scrollable: find
          .byWidgetPredicate((w) => w is Scrollable && w.axis == Axis.vertical)
          .first,
    );
    await tester.pumpAndSettle();
    final weightCard = find.ancestor(
      of: find.text('وزن (۳۰ ثبت اخیر)'),
      matching: find.byType(SoftCard),
    );
    final chart = find.descendant(
      of: weightCard,
      matching: find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter != null,
      ),
    );
    expect(chart, findsOneWidget);
    expect(tester.getSize(chart).height, 160);
    expect(find.textContaining('آخرین:'), findsOneWidget);
    expect(state.data.weights.last.kg, 79.5);
    expect(tester.takeException(), isNull);
  });

  testWidgets('photo flow: confirm candidate → portion sheet → draft', (
    tester,
  ) async {
    FoodClassifier.instance = _StubClassifier(
      ClassificationResult([ClassifiedCandidate(target, 0.72)]),
    );
    photoAcquirer = (_) async => Uint8List.fromList([1, 2, 3]);
    await tester.pumpWidget(wrap(state));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('عکس غذا'));
    await tester.pumpAndSettle();
    expect(find.text('این غذا رو می‌بینم؟'), findsOneWidget);

    await tester.tap(find.text('آره، همینه'));
    await tester.pumpAndSettle();
    expect(find.textContaining('مقدار مصرف'), findsOneWidget);

    // The sheet's buttons can sit below the 800×600 test viewport.
    await tester.ensureVisible(find.text('افزودن'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('افزودن'));
    await tester.pumpAndSettle();
    // Draft shows the recognized food with an estimated-confidence chip.
    expect(find.text(target.nameFa), findsWidgets);
    expect(find.byIcon(Icons.remove_circle_outline), findsOneWidget);
  });

  testWidgets('photo flow: «درست نیست» moves to the next candidate', (
    tester,
  ) async {
    FoodClassifier.instance = _StubClassifier(
      ClassificationResult([
        ClassifiedCandidate(target, 0.6),
        ClassifiedCandidate(alt, 0.25),
      ]),
    );
    photoAcquirer = (_) async => Uint8List.fromList([1, 2, 3]);
    await tester.pumpWidget(wrap(state));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('عکس غذا'));
    await tester.pumpAndSettle();
    expect(find.text(target.nameFa), findsOneWidget);
    await tester.tap(find.text('درست نیست'));
    await tester.pumpAndSettle();
    expect(find.text(alt.nameFa), findsOneWidget);
    // No more candidates: choosing «درست نیست» again falls back to search.
    expect(find.text('آره، همینه'), findsOneWidget);
  });

  testWidgets('low-confidence photo result opens manual search', (
    tester,
  ) async {
    FoodClassifier.instance = _StubClassifier(
      ClassificationResult([ClassifiedCandidate(target, 0.30)]),
    );
    photoAcquirer = (_) async => Uint8List.fromList([1, 2, 3]);
    await tester.pumpWidget(wrap(state));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('عکس غذا'));
    await tester.pumpAndSettle();
    // Candidate dialog must NOT appear; search field is open and pre-filled.
    expect(find.text('این غذا رو می‌بینم؟'), findsNothing);
    expect(find.text('جست‌وجوی غذای ایرانی'), findsWidgets); // hint + card
    await tester.pump();
    expect(find.textContaining('جست‌وجوی غذای ایرانی'), findsWidgets);
  });

  testWidgets('cancelled photo acquisition shows a hint, not a crash', (
    tester,
  ) async {
    photoAcquirer = (_) async => null;
    await tester.pumpWidget(wrap(state));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('عکس غذا'));
    await tester.pumpAndSettle();
    expect(find.textContaining('عکسی گرفته نشد'), findsOneWidget);
  });
}
