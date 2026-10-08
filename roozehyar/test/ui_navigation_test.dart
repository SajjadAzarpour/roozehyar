import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/core/ui/theme.dart';
import 'package:roozehyar/core/app_music.dart';
import 'package:roozehyar/core/jalali/jalali.dart';
import 'package:roozehyar/data/models.dart';
import 'package:roozehyar/data/store.dart';
import 'package:roozehyar/domain/fasting/fasting.dart';
import 'package:roozehyar/domain/food/food.dart';
import 'package:roozehyar/main.dart';
import 'package:roozehyar/state/app_state.dart';
import 'package:roozehyar/ui/root.dart';
import 'package:roozehyar/ui/screens/add_meal_screen.dart';
import 'package:roozehyar/ui/screens/diary_screen.dart';
import 'package:roozehyar/ui/screens/fasting_screen.dart';
import 'package:roozehyar/ui/screens/learning_screen.dart';
import 'package:roozehyar/ui/screens/missions_screen.dart';
import 'package:roozehyar/ui/screens/more_screen.dart';
import 'package:roozehyar/ui/screens/plan_screen.dart';
import 'package:roozehyar/ui/screens/settings_screen.dart';
import 'package:roozehyar/ui/screens/suggestion_screen.dart';
import 'package:roozehyar/ui/screens/wellbeing_screen.dart';
import 'package:roozehyar/ui/widgets/common.dart';
import 'package:roozehyar/ui/widgets/food_artwork.dart';

const _previewKey = ValueKey('ui-preview');
const _capture = bool.fromEnvironment('UI_REVIEW_CAPTURE');

Widget _app(AppState state, {bool dark = false, double textScale = 1}) =>
    RepaintBoundary(
      key: _previewKey,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: dark ? AppTheme.dark() : AppTheme.light(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: child!,
          ),
        ),
        home: AppScope(
          state: state,
          child: RootShell(state: state),
        ),
      ),
    );

Future<void> _capturePreview(WidgetTester tester, String name) async {
  if (!_capture) return;
  // Headless widget tests do not wait for native image decoding automatically.
  final context = tester.element(find.byType(Scaffold).last);
  final images = tester.widgetList<Image>(find.byType(Image)).toList();
  await tester.runAsync(() async {
    await Future.wait(
      images.map((image) => precacheImage(image.image, context)),
    );
  });
  await tester.pump();
  await tester.runAsync(() async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(_previewKey),
    );
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final directory = Directory('build/ui_review')..createSync(recursive: true);
    await File(
      '${directory.path}/$name.png',
    ).writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory temporaryDirectory;
  late AppState state;

  setUpAll(() async {
    await MusicTrack.catalog();
    final fonts = FontLoader('Vazirmatn');
    for (final weight in ['Regular', 'Medium', 'Bold']) {
      fonts.addFont(rootBundle.load('assets/fonts/Vazirmatn-$weight.ttf'));
    }
    await fonts.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });

  setUp(() async {
    temporaryDirectory = Directory.systemTemp.createTempSync('rz_navigation');
    Store.dirOverride = temporaryDirectory;
    state = await AppState.boot();
    state.data = state.data.copyWith(onboarded: true);
  });

  tearDown(() {
    state.dispose();
    Store.dirOverride = null;
    temporaryDirectory.deleteSync(recursive: true);
  });

  Future<void> mount(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    bool dark = false,
    double scale = 1,
  }) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    addTearDown(() => tester.pumpWidget(const SizedBox.shrink()));
    await tester.pumpWidget(_app(state, dark: dark, textScale: scale));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'dock opens routes and preserves the active tab on meal capture',
    (tester) async {
      await mount(tester);
      expect(find.byType(MoreScreen, skipOffstage: false), findsNothing);
      expect(find.byType(FastingScreen, skipOffstage: false), findsNothing);
      await _capturePreview(tester, 'home-light');

      await tester.tap(find.byKey(const ValueKey('nav-more')));
      await tester.pumpAndSettle();
      expect(find.text('فضای شخصی تو'), findsOneWidget);
      await _capturePreview(tester, 'menu-light');

      final list = find
          .descendant(
            of: find.byKey(const ValueKey('menu-list')),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('غذا و وعده‌ها'),
        180,
        scrollable: list,
      );
      expect(find.text('غذا و وعده‌ها'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('دفترچه غذایی'),
        180,
        scrollable: list,
      );
      await tester.tap(find.text('دفترچه غذایی'));
      // The empty diary has a continuous decorative float animation.
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(DiaryScreen), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(MoreScreen), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('nav-add-meal')));
      // Meal-entry artwork intentionally floats while this route is visible.
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(AddMealScreen), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(MoreScreen), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byKey(const ValueKey('nav-fasting')));
      await tester.pumpAndSettle();
      expect(find.byType(FastingScreen), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('nav-more')));
      await tester.pumpAndSettle();
      expect(find.text('دفترچه غذایی').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);

      if (_capture) {
        final today = JalaliDate.fromDateTime(state.now);
        state.data = state.data.copyWith(
          meals: [
            for (final offset in [0, -1, -3, -5])
              Meal(
                uid: 'preview-meal-$offset',
                dateKey: today.addDays(offset).key,
                type: MealType.lunch,
                items: [
                  MealItem(
                    uid: 'preview-item-$offset',
                    foodId: 'joojeh-kabab',
                    nameFa: 'جوجه‌کباب',
                    grams: 180,
                    nutrients: const Nutrients(
                      kcal: 1260,
                      protein: 68,
                      fat: 48,
                      carbs: 120,
                      fiber: 18,
                    ),
                    confidence: Confidence.high,
                  ),
                ],
                loggedAtUtc: state.now.toUtc(),
              ),
          ],
          water: [WaterEntry(dateKey: today.key, ml: 1250)],
          weights: [
            for (var i = 0; i < 8; i++)
              WeightEntry(
                dateKey: today.addDays(i * 3 - 21).key,
                kg: 78 - i * 0.2,
              ),
          ],
          sessions: FastingSession(
            id: 'preview-fast',
            scheduleId: '16x8',
            targetHours: 16,
            startedAtUtc: state.now.toUtc().subtract(
              const Duration(hours: 6, minutes: 24),
            ),
          ),
          history: [
            for (final offset in [-1, -3, -5])
              FastHistory(
                sessionId: 'preview-history-$offset',
                dateKey: today.addDays(offset).key,
                targetHours: 16,
                actualHours: offset == -3 ? 10 : 16,
                completed: offset != -3,
              ),
          ],
        );
        state.notifyListeners();
        await tester.tap(find.byKey(const ValueKey('nav-fasting')));
        await tester.pumpAndSettle();
        await _capturePreview(tester, 'fasting-active-light');
        await tester.tap(find.byKey(const ValueKey('nav-progress')));
        await tester.pumpAndSettle();
        await _capturePreview(tester, 'progress-light');
        await tester.tap(find.byKey(const ValueKey('nav-home')));
        await tester.pumpAndSettle();
        await _capturePreview(tester, 'dashboard-filled-light');
        final homeList = find
            .descendant(
              of: find.byKey(const ValueKey('home-list')),
              matching: find.byType(Scrollable),
            )
            .first;
        await tester.scrollUntilVisible(
          find.byType(FoodArtwork).first,
          140,
          scrollable: homeList,
        );
        await tester.pumpAndSettle();
        await _capturePreview(tester, 'home-food-gallery');
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('hydration-card')),
          200,
          scrollable: homeList,
        );
        await tester.pumpAndSettle();
        await _capturePreview(tester, 'dashboard-details-light');
        await tester.pumpWidget(_app(state, dark: true));
        await tester.pumpAndSettle();
        await _capturePreview(tester, 'dashboard-details-dark');
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(_app(state));
        await tester.pumpAndSettle();
        for (final (screen, filename) in <(Widget, String)>[
          (const SuggestionScreen(), 'food-suggestions-light'),
          (const PlanScreen(), 'food-plan-light'),
          (const DiaryScreen(), 'food-diary-light'),
          (const WellbeingScreen(), 'wellbeing-garden-light'),
          (const LearningScreen(), 'learning-library-light'),
          (const MissionsScreen(), 'missions-garden-light'),
        ]) {
          final routeContext = tester.element(find.byType(Scaffold).last);
          pushScoped(routeContext, screen);
          await tester.pumpAndSettle();
          if (screen is PlanScreen || screen is DiaryScreen) {
            final list = find
                .byWidgetPredicate(
                  (w) => w is Scrollable && w.axis == Axis.vertical,
                )
                .first;
            await tester.scrollUntilVisible(
              find.byType(FoodArtwork).first,
              160,
              scrollable: list,
            );
            await tester.pumpAndSettle();
          }
          await _capturePreview(tester, filename);
          expect(tester.takeException(), isNull);
          await tester.pageBack();
          await tester.pumpAndSettle();
        }
        pushScoped(
          tester.element(find.byType(Scaffold).last),
          const SettingsScreen(),
        );
        await tester.pumpAndSettle();
        final settingsList = find
            .byWidgetPredicate(
              (widget) => widget is Scrollable && widget.axis == Axis.vertical,
            )
            .first;
        final musicPicker = find.byKey(const ValueKey('music-picker-open'));
        await tester.scrollUntilVisible(
          musicPicker,
          180,
          scrollable: settingsList,
        );
        await tester.pumpAndSettle();
        await _capturePreview(tester, 'settings-audio-light');
        await tester.tap(musicPicker);
        await tester.pumpAndSettle();
        await _capturePreview(tester, 'music-picker-light');
        await tester.pumpWidget(_app(state, dark: true));
        await tester.pumpAndSettle();
        await _capturePreview(tester, 'music-picker-dark');
        expect(tester.takeException(), isNull);
        Navigator.of(
          tester.element(find.byKey(const ValueKey('music-picker-list'))),
        ).pop();
        await tester.pumpAndSettle();
        await tester.pageBack();
        await tester.pumpAndSettle();
        await tester.pumpWidget(_app(state));
        await tester.pumpAndSettle();
        pushScoped(
          tester.element(find.byType(Scaffold).last),
          const AddMealScreen(),
        );
        await tester.pumpAndSettle();
        await _capturePreview(tester, 'meal-entry-actions-light');
        final smartInput = find.byKey(const ValueKey('smart-food-input'));
        await tester.ensureVisible(smartInput);
        await tester.enterText(smartInput, 'قور');
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('food-suggestion-ghormeh-sabzi')),
          findsOneWidget,
        );
        await _capturePreview(tester, 'food-typing-suggestions-light');
        await tester.enterText(smartInput, '');
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        final searchButton = find.ancestor(
          of: find.text('جست‌وجوی غذای ایرانی'),
          matching: find.byWidgetPredicate(
            (widget) => widget is OutlinedButton,
          ),
        );
        final addList = find
            .descendant(
              of: find.byKey(const ValueKey('add-meal-list')),
              matching: find.byType(Scrollable),
            )
            .first;
        await tester.scrollUntilVisible(searchButton, 160, scrollable: addList);
        await tester.tap(searchButton);
        await tester.pumpAndSettle();
        final foodSearch = find.byWidgetPredicate(
          (w) =>
              w is TextField &&
              w.decoration?.hintText == 'جست‌وجوی غذای ایرانی',
        );
        await tester.enterText(foodSearch, 'قورمه');
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        // Search replaces the introductory image in this same route. Bring
        // its field back into view before following a stable result key;
        // `.first` can otherwise change as earlier results leave the cache.
        expect(find.byType(AddMealScreen), findsOneWidget);
        await tester.ensureVisible(foodSearch);
        await tester.pumpAndSettle();
        final ghormehResult = find.byKey(
          const ValueKey('search-food-ghormeh-sabzi'),
        );
        await tester.scrollUntilVisible(
          ghormehResult,
          160,
          scrollable: addList,
        );
        await tester.pumpAndSettle();
        final ghormehArtwork = find.descendant(
          of: ghormehResult,
          matching: find.byType(FoodArtwork),
        );
        expect(ghormehArtwork, findsOneWidget);
        await _capturePreview(tester, 'food-search-light');
        await tester.tap(ghormehArtwork);
        await tester.pumpAndSettle();
        await _capturePreview(tester, 'food-enlarged-light');
        expect(find.byType(InteractiveViewer), findsOneWidget);
        final detailList = find
            .descendant(
              of: find.byKey(const ValueKey('food-detail-scroll')),
              matching: find.byType(Scrollable),
            )
            .first;
        await tester.scrollUntilVisible(
          find.text('دستور تهیه'),
          180,
          scrollable: detailList,
        );
        await tester.pumpAndSettle();
        await _capturePreview(tester, 'food-recipe-steps-light');
        await tester.tap(find.byTooltip('بستن تصویر'));
        await tester.pumpAndSettle();
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    },
  );

  for (final dark in [false, true]) {
    testWidgets('menu and dock fit 320px with large text, dark=$dark', (
      tester,
    ) async {
      await mount(tester, size: const Size(320, 800), dark: dark, scale: 2);
      expect(tester.takeException(), isNull);
      final semantics = tester.ensureSemantics();
      await tester.tap(find.byKey(const ValueKey('nav-more')));
      await tester.pumpAndSettle();
      try {
        expect(find.bySemanticsLabel('بیشتر'), findsOneWidget);
      } finally {
        semantics.dispose();
      }
      expect(tester.takeException(), isNull);
      await _capturePreview(
        tester,
        dark ? 'menu-dark-large' : 'menu-light-large',
      );

      final list = find
          .descendant(
            of: find.byKey(const ValueKey('menu-list')),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('تنظیمات'),
        240,
        scrollable: list,
      );
      await tester.pumpAndSettle();
      expect(find.text('تنظیمات').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('dark menu fits tablet and retains grouped shortcuts', (
    tester,
  ) async {
    await mount(tester, size: const Size(1024, 768), dark: true);
    await tester.tap(find.byKey(const ValueKey('nav-more')));
    await tester.pumpAndSettle();
    await _capturePreview(tester, 'menu-dark-tablet');
    expect(find.text('برنامه هفته و لیست خرید'), findsOneWidget);
    expect(find.text('ماموریت‌ها و جوایز'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('app detaches preference listener when removed', (tester) async {
    await tester.pumpWidget(RoozehyarApp(state: state));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() => state.setDarkMode(true));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('clock refreshes on tab changes, resume and foreground minutes', (
    tester,
  ) async {
    await mount(tester);
    state.now = DateTime.now().subtract(const Duration(days: 1));
    await tester.tap(find.byKey(const ValueKey('nav-fasting')));
    await tester.pumpAndSettle();
    expect(DateTime.now().difference(state.now).inSeconds.abs(), lessThan(5));

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    state.now = DateTime.now().subtract(const Duration(days: 1));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(DateTime.now().difference(state.now).inSeconds.abs(), lessThan(5));

    state.now = DateTime.now().subtract(const Duration(days: 1));
    await tester.pump(const Duration(minutes: 1));
    expect(DateTime.now().difference(state.now).inSeconds.abs(), lessThan(5));
    expect(tester.takeException(), isNull);
  });
}
