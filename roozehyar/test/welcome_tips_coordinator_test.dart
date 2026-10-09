import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/core/app_music.dart';
import 'package:roozehyar/core/bazaar_billing.dart';
import 'package:roozehyar/data/store.dart';
import 'package:roozehyar/data/subscription_store.dart';
import 'package:roozehyar/data/welcome_tip_store.dart';
import 'package:roozehyar/domain/subscription/subscription_access.dart';
import 'package:roozehyar/domain/welcome/welcome_tip.dart';
import 'package:roozehyar/domain/welcome/welcome_tip_repository.dart';
import 'package:roozehyar/main.dart';
import 'package:roozehyar/state/app_state.dart';
import 'package:roozehyar/ui/root.dart';
import 'package:roozehyar/ui/screens/onboarding.dart';
import 'package:roozehyar/ui/screens/subscription_screen.dart';
import 'package:roozehyar/ui/screens/welcome_tips_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('ir.roozehyar/sounds');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late Directory directory;
  AppState? state;
  late WelcomeTipRepository repository;
  final plays = <String>[];
  var now = DateTime.utc(2026, 10, 8, 12);

  setUpAll(() async => await MusicTrack.catalog());
  setUp(() {
    directory = Directory.systemTemp.createTempSync('fastino_tip_entry_');
    Store.dirOverride = directory;
    state = null;
    now = DateTime.utc(2026, 10, 8, 12);
    plays.clear();
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'play') {
        plays.add((call.arguments as Map)['cue'] as String);
      }
      return ['prepare', 'play', 'playMusic'].contains(call.method)
          ? true
          : null;
    });
    repository = WelcomeTipRepository(
      catalog: WelcomeTipCatalog(
        motivation: [
          for (var i = 0; i < 10; i++)
            WelcomeTip(
              id: 'm$i',
              category: 'انگیزه',
              text: 'یادآوری تازه شماره $i',
            ),
        ],
        science: [
          for (var i = 0; i < 10; i++)
            WelcomeTip(
              id: 's$i',
              category: 'تغذیه',
              text: 'نکته تازه شماره $i',
              sourceId: 'source',
            ),
        ],
        sources: const [
          WelcomeTipSource(
            id: 'source',
            titleFa: 'سازمان جهانی بهداشت',
            url:
                'https://www.who.int/news-room/fact-sheets/detail/healthy-diet',
          ),
        ],
      ),
      store: WelcomeTipStore(directory: directory),
      random: Random(6),
    );
  });
  tearDown(() {
    state?.dispose();
    Store.dirOverride = null;
    messenger.setMockMethodCallHandler(channel, null);
    directory.deleteSync(recursive: true);
  });

  Future<AppState> boot({bool onboarded = true, bool muted = false}) async {
    final access = await SubscriptionAccess.boot(
      store: SubscriptionStore(directory: directory),
      // These entry/sound tests do not host Bazaar's native channel. Keep
      // unrelated billing refreshes out of welcome presentation timing.
      billing: PlatformBazaarBilling(rsaPublicKey: ''),
      now: () => now,
    );
    final app = state = await AppState.boot(subscription: access);
    app.data = app.data.copyWith(onboarded: onboarded, soundEnabled: !muted);
    return app;
  }

  Future<void> drain(WidgetTester tester) async {
    var completed = false;
    Future.wait([
      repository.flush(),
      if (state != null) state!.subscription.flush(),
    ]).then((_) => completed = true);
    for (var i = 0; i < 200 && !completed; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 10));
    }
    expect(completed, isTrue, reason: 'Entry history did not complete.');
  }

  Future<void> mount(WidgetTester tester, AppState app) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpWidget(RoozehyarApp(state: app, welcomeTips: repository));
    await drain(tester);
    // Let asynchronous history plus the single entrance cue complete.
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 3)),
      );
      await tester.pump(const Duration(milliseconds: 25));
    }
  }

  Future<void> showPending(WidgetTester tester) async {
    await tester.pump();
    await drain(tester);
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 3)),
      );
      await tester.pump(const Duration(milliseconds: 25));
    }
  }

  void entryTest(String name, Future<void> Function(WidgetTester) body) {
    testWidgets(name, (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      try {
        await body(tester);
      } finally {
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pumpWidget(const SizedBox.shrink());
        await drain(tester);
        await tester.binding.setSurfaceSize(null);
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }

  entryTest('cold entry shows one pair and one entrance cue above home', (
    tester,
  ) async {
    final app = (await tester.runAsync(() => boot()))!;
    await mount(tester, app);
    expect(find.byType(WelcomeTipsScreen), findsOneWidget);
    expect(plays.where((cue) => cue == 'favorite'), hasLength(1));
    await tester.pump(const Duration(seconds: 3));
    app.refreshClock();
    await tester.pump();
    expect(plays.where((cue) => cue == 'favorite'), hasLength(1));
    await tester.tap(find.byKey(const ValueKey('welcome-continue')));
    await tester.pumpAndSettle();
    expect(find.byType(WelcomeTipsScreen), findsNothing);
    expect(
      find.byKey(const ValueKey('nav-home')).hitTestable(),
      findsOneWidget,
    );
  });

  entryTest('first welcome waits for completed registration then appears', (
    tester,
  ) async {
    final app = (await tester.runAsync(() => boot(onboarded: false)))!;
    await mount(tester, app);
    expect(find.byType(OnboardingFlow), findsOneWidget);
    expect(find.byType(WelcomeTipsScreen), findsNothing);
    expect(plays.where((cue) => cue == 'favorite'), isEmpty);
    await tester.runAsync(() => app.completeOnboarding(app.data.profile));
    await showPending(tester);
    expect(find.byType(WelcomeTipsScreen), findsOneWidget);
    expect(find.byType(OnboardingFlow, skipOffstage: false), findsNothing);
    expect(plays.where((cue) => cue == 'favorite'), hasLength(1));
  });

  entryTest('real background return selects a fresh pair without stacking', (
    tester,
  ) async {
    final app = (await tester.runAsync(() => boot()))!;
    await mount(tester, app);
    final first = tester
        .widget<WelcomeTipsScreen>(find.byType(WelcomeTipsScreen))
        .pair;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await showPending(tester);
    final second = tester
        .widget<WelcomeTipsScreen>(find.byType(WelcomeTipsScreen))
        .pair;
    expect(second.motivation.id, isNot(first.motivation.id));
    expect(second.science.id, isNot(first.science.id));
    expect(find.byType(WelcomeTipsScreen, skipOffstage: false), findsOneWidget);
    expect(plays.where((cue) => cue == 'favorite'), hasLength(2));
  });

  entryTest(
    'inactive overlays and preference rebuilds do not create an entry',
    (tester) async {
      final app = (await tester.runAsync(() => boot()))!;
      await mount(tester, app);
      final first = tester
          .widget<WelcomeTipsScreen>(find.byType(WelcomeTipsScreen))
          .pair;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.runAsync(() => app.setDarkMode(true));
      await showPending(tester);
      expect(
        tester.widget<WelcomeTipsScreen>(find.byType(WelcomeTipsScreen)).pair,
        same(first),
      );
      expect(plays.where((cue) => cue == 'favorite'), hasLength(1));
    },
  );

  entryTest('a pending return waits for an existing modal to close', (
    tester,
  ) async {
    final app = (await tester.runAsync(() => boot()))!;
    await mount(tester, app);
    await tester.tap(find.byKey(const ValueKey('welcome-continue')));
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(RootShell));
    final navigator = Navigator.of(context);
    showDialog<void>(
      context: context,
      builder: (_) => const AlertDialog(content: Text('در حال ثبت')),
    );
    await tester.pumpAndSettle();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await showPending(tester);
    expect(find.byType(WelcomeTipsScreen), findsNothing);
    navigator.pop();
    await showPending(tester);
    expect(find.byType(WelcomeTipsScreen), findsOneWidget);
  });

  entryTest('subscription lock has priority and removes an open welcome page', (
    tester,
  ) async {
    final app = (await tester.runAsync(() => boot()))!;
    await mount(tester, app);
    expect(find.byType(WelcomeTipsScreen), findsOneWidget);
    now = now.add(const Duration(days: 30));
    app.subscription.refreshClock();
    await tester.pump();
    await drain(tester);
    await tester.pumpAndSettle();
    expect(find.byType(SubscriptionScreen), findsOneWidget);
    expect(find.byType(WelcomeTipsScreen, skipOffstage: false), findsNothing);
  });

  entryTest(
    'saved effect mute keeps the welcome page silent and back dismisses it',
    (tester) async {
      final app = (await tester.runAsync(() => boot(muted: true)))!;
      await mount(tester, app);
      expect(find.byType(WelcomeTipsScreen), findsOneWidget);
      expect(plays, isEmpty);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(WelcomeTipsScreen), findsNothing);
      expect(
        find.byKey(const ValueKey('nav-home')).hitTestable(),
        findsOneWidget,
      );
    },
  );
  entryTest('a newer entry retries when the previous pending request fails', (
    tester,
  ) async {
    final delayed = _DeferredFailureRepository(
      catalog: repository.catalog,
      store: WelcomeTipStore(directory: directory),
    );
    repository = delayed;
    final app = (await tester.runAsync(() => boot()))!;
    await mount(tester, app);
    expect(find.byType(WelcomeTipsScreen), findsNothing);
    expect(delayed.requests, 1);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    delayed.first.completeError(StateError('Simulated stale content failure'));
    await showPending(tester);
    expect(delayed.requests, 2);
    expect(find.byType(WelcomeTipsScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _DeferredFailureRepository extends WelcomeTipRepository {
  _DeferredFailureRepository({required super.catalog, required super.store});
  final first = Completer<WelcomeTipPair>();
  int requests = 0;

  @override
  Future<WelcomeTipPair> nextPair() =>
      ++requests == 1 ? first.future : super.nextPair();
}
