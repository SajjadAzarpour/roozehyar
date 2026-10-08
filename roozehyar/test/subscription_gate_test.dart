import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/core/bazaar_billing.dart';
import 'package:roozehyar/core/app_music.dart';
import 'package:roozehyar/data/store.dart';
import 'package:roozehyar/data/subscription_store.dart';
import 'package:roozehyar/domain/subscription/subscription_access.dart';
import 'package:roozehyar/domain/subscription/subscription_plan.dart';
import 'package:roozehyar/main.dart';
import 'package:roozehyar/state/app_state.dart';
import 'package:roozehyar/ui/root.dart';
import 'package:roozehyar/ui/screens/subscription_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final firstLaunch = DateTime.utc(2026, 10, 8, 9);
  late Directory temporaryDirectory;
  late DateTime now;
  late _FakeBilling billing;
  AppState? state;

  setUpAll(() async {
    await MusicTrack.catalog();
    final fonts = FontLoader('Vazirmatn');
    for (final weight in ['Regular', 'Medium', 'Bold']) {
      fonts.addFont(rootBundle.load('assets/fonts/Vazirmatn-$weight.ttf'));
    }
    await fonts.load();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });

  setUp(() {
    temporaryDirectory = Directory.systemTemp.createTempSync('rz_access_gate');
    Store.dirOverride = temporaryDirectory;
    now = firstLaunch;
    billing = _FakeBilling(() => now);
    state = null;
  });

  tearDown(() {
    state?.dispose();
    // The BODY finally block has already unmounted and durably drained I/O.
    // Awaiting a widget-zone future from global teardown can strand its
    // continuation after Flutter has disposed that test's fake async zone.
    Store.dirOverride = null;
    temporaryDirectory.deleteSync(recursive: true);
  });

  Future<AppState> boot({Duration elapsed = Duration.zero}) async {
    now = firstLaunch.add(elapsed);
    final store = SubscriptionStore(directory: temporaryDirectory);
    await store.save(
      SubscriptionSnapshot(firstLaunchUtc: firstLaunch, lastSeenUtc: now),
    );
    final access = await SubscriptionAccess.boot(
      store: store,
      billing: billing,
      now: () => now,
      resolvePlan: (id) {
        for (final plan in SubscriptionPlan.values) {
          if (plan.id == id) return plan;
        }
        return null;
      },
    );
    final app = state = await AppState.boot(subscription: access);
    app.data = app.data.copyWith(onboarded: true);
    return app;
  }

  Future<void> drainBilling(WidgetTester tester, AppState app) async {
    var flushed = false;
    Object? failure;
    app.subscription.flush().then(
      (_) => flushed = true,
      onError: (Object error) {
        failure = error;
        flushed = true;
      },
    );
    // File I/O needs the real event loop, while continuations created by
    // widget callbacks also need the widget test's fake microtask queue.
    for (
      var attempt = 0;
      attempt < 500 && (!flushed || app.subscription.isBusy);
      attempt++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
    expect(failure, isNull);
    expect(flushed, isTrue, reason: 'Subscription persistence did not finish.');
    expect(app.subscription.isBusy, isFalse);
  }

  Future<void> mount(WidgetTester tester, AppState app) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(RoozehyarApp(state: app));
    await drainBilling(tester, app);
    await tester.pumpAndSettle();
  }

  void gateTest(String name, Future<void> Function(WidgetTester) body) {
    testWidgets(name, (tester) async {
      try {
        await body(tester);
      } finally {
        final app = state;
        if (app != null) {
          await tester.pumpWidget(const SizedBox.shrink());
          await drainBilling(tester, app);
        }
      }
    });
  }

  gateTest('an initially expired install exposes only the subscription wall', (
    tester,
  ) async {
    final app = (await tester.runAsync(
      () => boot(elapsed: const Duration(days: 31)),
    ))!;
    await mount(tester, app);
    expect(app.subscription.isLocked, isTrue);
    expect(find.byType(SubscriptionScreen), findsOneWidget);
    expect(find.byType(RootShell, skipOffstage: false), findsNothing);
    expect(find.byKey(const ValueKey('nav-more')), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(SubscriptionScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  gateTest('expiry removes an open route and modal before blocking back', (
    tester,
  ) async {
    final app = (await tester.runAsync(() => boot()))!;
    await mount(tester, app);
    final navigator = Navigator.of(tester.element(find.byType(RootShell)));
    navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(
          body: Center(child: Text('صفحه باز پیش از پایان فرصت')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    showDialog<void>(
      context: tester.element(find.text('صفحه باز پیش از پایان فرصت')),
      builder: (_) => const AlertDialog(content: Text('پنجره باز آزمایشی')),
    );
    await tester.pumpAndSettle();
    expect(find.text('پنجره باز آزمایشی'), findsOneWidget);
    now = firstLaunch.add(const Duration(days: 30));
    app.subscription.refreshClock();
    await tester.pumpAndSettle();
    await drainBilling(tester, app);
    expect(find.byType(SubscriptionScreen), findsOneWidget);
    expect(find.text('پنجره باز آزمایشی', skipOffstage: false), findsNothing);
    expect(
      find.text('صفحه باز پیش از پایان فرصت', skipOffstage: false),
      findsNothing,
    );
    expect(find.byType(RootShell, skipOffstage: false), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(SubscriptionScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  gateTest('returning from background after 30 days locks immediately', (
    tester,
  ) async {
    final app = (await tester.runAsync(() => boot()))!;
    await mount(tester, app);
    expect(find.byType(RootShell), findsOneWidget);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    now = firstLaunch.add(const Duration(days: 30, seconds: 1));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    await drainBilling(tester, app);
    expect(find.byType(SubscriptionScreen), findsOneWidget);
    expect(find.byType(RootShell, skipOffstage: false), findsNothing);
    expect(tester.takeException(), isNull);
  });

  gateTest('the access timer locks at the exact 30 day boundary', (
    tester,
  ) async {
    final app = (await tester.runAsync(
      () =>
          boot(elapsed: const Duration(days: 30) - const Duration(seconds: 10)),
    ))!;
    await mount(tester, app);
    expect(find.byType(RootShell), findsOneWidget);
    now = firstLaunch.add(
      const Duration(days: 30) - const Duration(seconds: 1),
    );
    await tester.pump(const Duration(seconds: 9));
    expect(find.byType(RootShell), findsOneWidget);
    expect(find.byType(SubscriptionScreen), findsNothing);
    now = firstLaunch.add(const Duration(days: 30));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    await drainBilling(tester, app);
    expect(find.byType(SubscriptionScreen), findsOneWidget);
    expect(app.subscription.canAccess, isFalse);
    expect(tester.takeException(), isNull);
  });

  gateTest('buying from the wall mounts home without reviving old routes', (
    tester,
  ) async {
    billing.enabled = true;
    final app = (await tester.runAsync(() => boot()))!;
    await mount(tester, app);
    Navigator.of(tester.element(find.byType(RootShell))).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            const Scaffold(body: Center(child: Text('مسیر قدیمی پیش از خرید'))),
      ),
    );
    await tester.pumpAndSettle();
    now = firstLaunch.add(const Duration(days: 30));
    app.subscription.refreshClock();
    await tester.pumpAndSettle();
    await drainBilling(tester, app);
    expect(find.byType(SubscriptionScreen), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('subscription-buy-bottom')));
    await drainBilling(tester, app);
    await tester.pumpAndSettle();
    expect(billing.lastPurchasedPlan, SubscriptionPlan.monthly);
    expect(app.subscription.hasActiveSubscription, isTrue);
    expect(find.byType(SubscriptionScreen), findsNothing);
    expect(find.byType(RootShell), findsOneWidget);
    expect(
      find.text('مسیر قدیمی پیش از خرید', skipOffstage: false),
      findsNothing,
    );
    expect(find.byKey(const ValueKey('nav-more')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _FakeBilling implements BazaarBilling {
  _FakeBilling(this.now);
  final DateTime Function() now;
  bool enabled = false;
  final List<BazaarPurchase> receipts = [];
  SubscriptionPlan? lastPurchasedPlan;

  @override
  bool get configured => enabled;

  @override
  Future<List<BazaarProduct>> loadProducts() async => [
    for (final plan in SubscriptionPlan.values)
      BazaarProduct(
        productId: plan.id,
        title: plan.titleFa,
        description: '',
        price: '${plan.priceToman} تومان',
      ),
  ];

  @override
  Future<BazaarPurchase?> purchase(SubscriptionPlan plan) async {
    lastPurchasedPlan = plan;
    final receipt = BazaarPurchase(
      productId: plan.id,
      purchaseTimeUtc: now(),
      purchaseToken: 'verified-test-${plan.id}',
      originalJson: '{}',
      dataSignature: 'test-accepted-by-injected-gateway',
      verified: true,
      isTrial: false,
    );
    receipts.add(receipt);
    return receipt;
  }

  @override
  Future<List<BazaarPurchase>> restore() async => List.of(receipts);

  @override
  Future<bool> verifyCached(BazaarPurchase receipt) async => receipt.verified;

  @override
  Future<BazaarTrialInfo> checkTrial() async =>
      const BazaarTrialInfo(isAvailable: false, periodDays: 0);

  @override
  Future<void> dispose() async {}
}
