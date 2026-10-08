import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/core/app_sounds.dart';
import 'package:roozehyar/core/ui/theme.dart';
import 'package:roozehyar/data/store.dart';
import 'package:roozehyar/state/app_state.dart';
import 'package:roozehyar/ui/screens/add_meal_screen.dart';
import 'package:roozehyar/ui/screens/settings_screen.dart';
import 'package:roozehyar/ui/widgets/common.dart';

Widget _host(AppState state, Widget screen, {double scale = 1}) => MaterialApp(
  theme: AppTheme.light(),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(disableAnimations: true, textScaler: TextScaler.linear(scale)),
    child: Directionality(textDirection: TextDirection.rtl, child: child!),
  ),
  home: AppScope(state: state, child: screen),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('ir.roozehyar/sounds');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late Directory temporary;
  late AppState state;
  late PhotoAcquirer originalPhotoAcquirer;
  final calls = <MethodCall>[];

  List<String> getPlayedCues() => calls
      .where((call) => call.method == 'play')
      .map((call) => (call.arguments as Map)['cue'] as String)
      .toList();

  setUp(() async {
    temporary = Directory.systemTemp.createTempSync('fastino_sound_ui');
    Store.dirOverride = temporary;
    state = await AppState.boot();
    originalPhotoAcquirer = photoAcquirer;
    calls.clear();
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return ['prepare', 'play'].contains(call.method) ? true : null;
    });
  });

  tearDown(() async {
    photoAcquirer = originalPhotoAcquirer;
    AppSounds.instance.detach();
    state.dispose();
    await state.subscription.flush();
    Store.dirOverride = null;
    temporary.deleteSync(recursive: true);
    messenger.setMockMethodCallHandler(channel, null);
    debugDefaultTargetPlatformOverride = null;
  });

  Future<void> mount(
    WidgetTester tester,
    Widget screen, {
    bool soundEnabled = true,
    double scale = 1,
    double width = 360,
  }) async {
    await tester.binding.setSurfaceSize(Size(width, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    addTearDown(() => tester.pumpWidget(const SizedBox.shrink()));
    await tester.runAsync(() async {
      AppSounds.instance.attach(enabled: soundEnabled);
      await Future<void>.delayed(Duration.zero);
    });
    await tester.pumpWidget(_host(state, screen, scale: scale));
    await tester.pumpAndSettle();
    expect(getPlayedCues(), isEmpty, reason: 'Opening a screen stays silent.');
  }

  void soundWidgetTest(String name, Future<void> Function(WidgetTester) body) {
    testWidgets(name, (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      try {
        await body(tester);
      } finally {
        AppSounds.instance.detach();
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }

  soundWidgetTest('barcode choices reveal once and typing stays silent', (
    tester,
  ) async {
    await mount(tester, const AddMealScreen());
    await tester.tap(find.byKey(const ValueKey('add-meal-barcode-action')));
    await tester.pumpAndSettle();
    expect(find.text('اسکن زنده بارکد'), findsOneWidget);
    expect(getPlayedCues(), ['reveal']);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    final input = find.byKey(const ValueKey('smart-food-input'));
    await tester.ensureVisible(input);
    await tester.enterText(input, 'مر');
    await tester.pumpAndSettle();
    expect(getPlayedCues(), ['reveal']);
    expect(tester.takeException(), isNull);
  });

  soundWidgetTest('canceling photo acquisition never plays a capture cue', (
    tester,
  ) async {
    photoAcquirer = (_) async => null;
    await mount(tester, const AddMealScreen());
    await tester.tap(find.byKey(const ValueKey('add-meal-photo-action')));
    await tester.pumpAndSettle();
    expect(getPlayedCues(), ['reveal']);
    expect(
      find.text('عکسی گرفته نشد؛ غذای نزدیک رو خودت جستجو کن.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  soundWidgetTest(
    'all thirteen previews fit large text and respect muted effects',
    (tester) async {
      state.data = state.data.copyWith(soundEnabled: false);
      await mount(
        tester,
        const SettingsScreen(),
        soundEnabled: false,
        width: 320,
        scale: 2,
      );
      final preview = find.byKey(const ValueKey('sound-preview-selection'));
      await tester.scrollUntilVisible(
        preview,
        250,
        scrollable: find.byType(Scrollable).first,
        maxScrolls: 35,
      );
      await tester.pumpAndSettle();
      expect(UiSound.values, hasLength(13));
      for (final cue in UiSound.values) {
        final button = find.byKey(ValueKey('sound-preview-${cue.name}'));
        expect(button, findsOneWidget);
        expect(tester.widget<OutlinedButton>(button).onPressed, isNull);
      }
      expect(getPlayedCues(), isEmpty);
      expect(tester.takeException(), isNull);
    },
  );
  soundWidgetTest('rapid previews do not report a false device-volume fault', (
    tester,
  ) async {
    await mount(tester, const SettingsScreen());
    final completion = find.byKey(
      const ValueKey('sound-preview-fastingComplete'),
    );
    await tester.scrollUntilVisible(
      completion,
      250,
      scrollable: find.byType(Scrollable).first,
      maxScrolls: 35,
    );
    await tester.pumpAndSettle();
    await tester.tap(completion);
    await tester.pump();
    final navigation = find.byKey(const ValueKey('sound-preview-navigation'));
    await tester.ensureVisible(navigation);
    await tester.pumpAndSettle();
    await tester.tap(navigation);
    await tester.pump();
    expect(getPlayedCues(), ['fastingComplete']);
    expect(find.byType(SnackBar), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
