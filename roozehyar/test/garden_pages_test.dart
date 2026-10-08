import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/core/format.dart';
import 'package:roozehyar/core/jalali/jalali.dart';
import 'package:roozehyar/core/ui/theme.dart';
import 'package:roozehyar/data/models.dart';
import 'package:roozehyar/data/store.dart';
import 'package:roozehyar/domain/fasting/fasting.dart';
import 'package:roozehyar/state/app_state.dart';
import 'package:roozehyar/ui/screens/progress_screen.dart';
import 'package:roozehyar/ui/screens/wellbeing_screen.dart';
import 'package:roozehyar/ui/widgets/common.dart';
import 'package:roozehyar/ui/widgets/garden_stage_artwork.dart';

Widget _app(
  AppState state,
  Widget screen, {
  bool dark = true,
  double scale = 2,
}) => MaterialApp(
  theme: dark ? AppTheme.dark() : AppTheme.light(),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(textScaler: TextScaler.linear(scale), disableAnimations: true),
    child: Directionality(textDirection: TextDirection.rtl, child: child!),
  ),
  home: AppScope(state: state, child: screen),
);

Finder get _scroll => find
    .byWidgetPredicate(
      (widget) => widget is Scrollable && widget.axis == Axis.vertical,
    )
    .first;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory temporary;
  late AppState state;

  setUp(() async {
    temporary = Directory.systemTemp.createTempSync('rz_garden_pages');
    Store.dirOverride = temporary;
    state = await AppState.boot();
    state.data = state.data.copyWith(soundEnabled: false);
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

  testWidgets('garden atlas isolates complete stages in wide and tall slots', (
    tester,
  ) async {
    for (final slot in [const Size(300, 110), const Size(80, 140)]) {
      for (final stage in [-1, 0, 1, 2, 3, 4, 5, 99]) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: GardenStageArtwork(
                  stage: stage,
                  width: slot.width,
                  height: slot.height,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final clip = tester.getRect(
          find.byKey(const ValueKey('garden-stage-cell')),
        );
        final atlas = tester.getRect(
          find.byKey(const ValueKey('garden-stage-atlas')),
        );
        final cell = stage.clamp(0, 5);
        final expectedTop = cell < 3 ? 0.0 : 468.0;
        final expectedHeight = cell < 3 ? 468.0 : 556.0;
        final pixelScale = atlas.width / 1536;
        expect(
          (clip.left - atlas.left) / pixelScale,
          closeTo(cell % 3 * 512, .01),
        );
        expect((clip.top - atlas.top) / pixelScale, closeTo(expectedTop, .01));
        expect(clip.width / pixelScale, closeTo(512, .01));
        expect(clip.height / pixelScale, closeTo(expectedHeight, .01));
        expect(clip.width, lessThanOrEqualTo(slot.width));
        expect(clip.height, lessThanOrEqualTo(slot.height));
        expect(tester.takeException(), isNull);
      }
    }
  });

  testWidgets(
    'scenic progress preserves earned stage and filled narrow history',
    (tester) async {
      await narrow(tester);
      final today = JalaliDate.today();
      state.data = state.data.copyWith(
        xp: 450,
        weights: [
          WeightEntry(dateKey: today.addDays(-1).key, kg: 76.5),
          WeightEntry(dateKey: today.key, kg: 76.2),
        ],
        measurements: [
          BodyMeasurement(
            dateKey: today.key,
            waistCm: 89.5,
            hipCm: 98.3,
            neckCm: 34,
            armCm: 28,
          ),
        ],
        history: [
          FastHistory(
            sessionId: 'garden-complete',
            dateKey: today.key,
            targetHours: 16,
            actualHours: 16.2,
            completed: true,
          ),
          FastHistory(
            sessionId: 'garden-early',
            dateKey: today.addDays(-1).key,
            targetHours: 16,
            actualHours: 8.5,
            completed: false,
          ),
        ],
      );
      await tester.pumpWidget(_app(state, const ProgressScreen()));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<AppImage>(
              find.byKey(const ValueKey('progress-garden-scene')),
            )
            .name,
        'persian_progress_path_v1',
      );
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('progress-current-garden')),
        200,
        scrollable: _scroll,
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<GardenStageArtwork>(
              find.byKey(const ValueKey('progress-current-garden')),
            )
            .stage,
        3,
      );
      expect(find.text('مرحله ${Fmt.n(4)} از ${Fmt.n(6)}'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('خلاصه فست‌ها'),
        200,
        scrollable: _scroll,
      );
      await tester.pumpAndSettle();
      expect(
        find.text('${Fmt.n('16.2')} / ${Fmt.n('16.0')} ساعت'),
        findsOneWidget,
      );
      expect(find.textContaining('پایان زودتر'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'new check-in counts only explicit selections and remains a draft',
    (tester) async {
      await narrow(tester);
      await tester.pumpWidget(
        _app(state, const WellbeingScreen(), dark: false, scale: 1),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('${Fmt.n(0)} از ${Fmt.n(4)} بخش انتخاب شده'),
        findsOneWidget,
      );
      final choice = find.byKey(const ValueKey('wellbeing-mood-5'));
      await tester.scrollUntilVisible(choice, 180, scrollable: _scroll);
      await tester.pumpAndSettle();
      await tester.tap(choice);
      await tester.pumpAndSettle();
      expect(find.text('حال انتخابی: عالی'), findsOneWidget);
      expect(state.data.wellbeing, isEmpty);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('wellbeing-selection-count')),
        -180,
        scrollable: _scroll,
      );
      await tester.pumpAndSettle();
      expect(
        find.text('${Fmt.n(1)} از ${Fmt.n(4)} بخش انتخاب شده'),
        findsOneWidget,
      );
      // Touching the initially displayed midpoint explicitly selects 3.
      final hunger = find.byKey(
        const ValueKey('wellbeing-slider-hunger_bowl_slider'),
      );
      await tester.scrollUntilVisible(hunger, 180, scrollable: _scroll);
      await tester.pumpAndSettle();
      await tester.tap(hunger);
      await tester.pumpAndSettle();
      expect(tester.widget<Slider>(hunger).value, 3);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('wellbeing-selection-count')),
        -180,
        scrollable: _scroll,
      );
      await tester.pumpAndSettle();
      expect(
        find.text('${Fmt.n(2)} از ${Fmt.n(4)} بخش انتخاب شده'),
        findsOneWidget,
      );
      expect(state.data.wellbeing, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'editing mood preserves the saved check-in at narrow large text',
    (tester) async {
      await narrow(tester);
      state.data = state.data.copyWith(
        xp: 100,
        wellbeing: [
          WellbeingEntry(
            dateKey: todayKey(),
            hunger: 2,
            energy: 4,
            mood: 3,
            sleepQuality: 5,
            headache: true,
            note: 'یادداشت امروز من',
          ),
        ],
      );
      await tester.pumpWidget(
        _app(
          state,
          Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () => pushScoped(context, const WellbeingScreen()),
                  child: const Text('باز کردن ثبت حال'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('باز کردن ثبت حال'));
      await tester.pumpAndSettle();
      expect(
        find.text('${Fmt.n(4)} از ${Fmt.n(4)} بخش انتخاب شده'),
        findsOneWidget,
      );
      final choice = find.byKey(const ValueKey('wellbeing-mood-4'));
      await tester.scrollUntilVisible(choice, 180, scrollable: _scroll);
      await tester.pumpAndSettle();
      await tester.tap(choice);
      await tester.pumpAndSettle();
      expect(state.data.wellbeing.single.mood, 3);
      await tester.scrollUntilVisible(
        find.text('ثبت'),
        180,
        scrollable: _scroll,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.runAsync(() async {
        final saved = Completer<void>();
        void didSave() {
          if (state.data.wellbeing.single.mood == 4 && !saved.isCompleted) {
            saved.complete();
          }
        }

        state.addListener(didSave);
        try {
          await tester.tap(find.text('ثبت'));
          await saved.future;
        } finally {
          state.removeListener(didSave);
        }
      });
      await tester.pumpAndSettle();
      final persisted = await tester.runAsync(() => Store().load());
      final entry = persisted!.wellbeing.single;
      expect(entry.mood, 4);
      expect(entry.hunger, 2);
      expect(entry.energy, 4);
      expect(entry.sleepQuality, 5);
      expect(entry.headache, isTrue);
      expect(entry.note, 'یادداشت امروز من');
      expect(persisted.xp, 100);
      expect(find.text('باز کردن ثبت حال'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
