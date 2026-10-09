import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/core/bazaar_billing.dart';
import 'package:roozehyar/core/ui/theme.dart';
import 'package:roozehyar/data/store.dart';
import 'package:roozehyar/data/subscription_store.dart';
import 'package:roozehyar/domain/subscription/subscription_access.dart';
import 'package:roozehyar/domain/subscription/subscription_plan.dart';
import 'package:roozehyar/state/app_state.dart';
import 'package:roozehyar/ui/screens/settings_screen.dart';
import 'package:roozehyar/ui/screens/subscription_screen.dart';
import 'package:roozehyar/ui/widgets/common.dart';

const _previewKey = ValueKey('subscription-preview');
const _capture = bool.fromEnvironment('UI_REVIEW_CAPTURE');

Widget _app(
  AppState state, {
  bool locked = false,
  bool settings = false,
  bool dark = false,
  double textScale = 1,
}) => RepaintBoundary(
  key: _previewKey,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: dark ? AppTheme.dark() : AppTheme.light(),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(textScale),
        disableAnimations: true,
      ),
      child: Directionality(textDirection: TextDirection.rtl, child: child!),
    ),
    home: AppScope(
      state: state,
      child: settings
          ? const SettingsScreen()
          : SubscriptionScreen(access: state.subscription, locked: locked),
    ),
  ),
);

Future<void> _capturePreview(WidgetTester tester, String name) async {
  if (!_capture) return;
  final context = tester.element(find.byType(Scaffold).last);
  await tester.runAsync(() async {
    await Future.wait(
      tester
          .widgetList<Image>(find.byType(Image))
          .map((image) => precacheImage(image.image, context)),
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
  AppState? state;

  setUpAll(() async {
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
    temporaryDirectory = Directory.systemTemp.createTempSync('rz_subscription');
    Store.dirOverride = temporaryDirectory;
    state = null;
  });

  tearDown(() async {
    state?.dispose();
    await state?.subscription.flush();
    Store.dirOverride = null;
    temporaryDirectory.deleteSync(recursive: true);
  });

  Future<AppState> boot({
    bool expired = false,
    Duration elapsed = Duration.zero,
    BazaarBilling? billing,
  }) async {
    if (expired || elapsed > Duration.zero) {
      final now = DateTime.now().toUtc();
      await SubscriptionStore(directory: temporaryDirectory).save(
        SubscriptionSnapshot(
          firstLaunchUtc: now.subtract(
            expired
                ? SubscriptionAccess.trialDuration + const Duration(days: 1)
                : elapsed,
          ),
          lastSeenUtc: now,
        ),
      );
    }
    if (billing != null) {
      final access = await SubscriptionAccess.boot(
        store: SubscriptionStore(directory: temporaryDirectory),
        billing: billing,
      );
      return state = await AppState.boot(subscription: access);
    }
    return state = await AppState.boot();
  }

  Future<void> mount(
    WidgetTester tester,
    AppState state, {
    bool locked = false,
    bool settings = false,
    bool dark = false,
    Size size = const Size(390, 844),
    double scale = 1,
  }) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    addTearDown(() => tester.pumpWidget(const SizedBox.shrink()));
    await tester.pumpWidget(
      _app(
        state,
        locked: locked,
        settings: settings,
        dark: dark,
        textScale: scale,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> reveal(WidgetTester tester, String key) async {
    await tester.scrollUntilVisible(
      find.byKey(ValueKey(key)),
      260,
      scrollable: find.descendant(
        of: find.byKey(const ValueKey('subscription-list')),
        matching: find.byType(Scrollable),
      ),
      maxScrolls: 35,
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'trial page selects all durations and guards unconfigured billing',
    (tester) async {
      final app = (await tester.runAsync(
        () => boot(billing: PlatformBazaarBilling(rsaPublicKey: '')),
      ))!;
      await mount(tester, app);
      expect(find.text('۳۰ روز مهمان فستینو هستی'), findsOneWidget);
      await _capturePreview(tester, 'subscription-trial-light');
      for (final plan in ['monthly', 'quarterly', 'halfYear', 'yearly']) {
        await reveal(tester, 'subscription-plan-$plan');
      }
      await tester.tap(find.byKey(const ValueKey('subscription-plan-yearly')));
      await reveal(tester, 'subscription-buy');
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey('subscription-selected-summary')),
            )
            .data,
        contains('همراه'),
      );
      expect(find.text('پرداخت بازار هنوز پیکربندی نشده است.'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.byKey(const ValueKey('subscription-buy')),
            )
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widget<OutlinedButton>(
              find.byKey(const ValueKey('subscription-restore')),
            )
            .onPressed,
        isNull,
      );
      await _capturePreview(tester, 'subscription-checkout-light');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('trial progress shows half remaining after fifteen days', (
    tester,
  ) async {
    final app = (await tester.runAsync(
      () => boot(elapsed: const Duration(days: 15)),
    ))!;
    expect(app.subscription.isTrial, isTrue);
    await mount(tester, app);
    expect(find.text('۳۰ روز مهمان فستینو هستی'), findsOneWidget);
    expect(
      tester
          .widget<LinearProgressIndicator>(
            find.descendant(
              of: find.byKey(const ValueKey('subscription-access-status')),
              matching: find.byType(LinearProgressIndicator),
            ),
          )
          .value,
      closeTo(0.5, 0.001),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('expired access has no back action and blocks popping', (
    tester,
  ) async {
    final app = (await tester.runAsync(() => boot(expired: true)))!;
    expect(app.subscription.isLocked, isTrue);
    await mount(tester, app, locked: true);
    expect(find.text('برای ادامه، اشتراک تهیه کن'), findsOneWidget);
    expect(find.byKey(const ValueKey('subscription-back')), findsNothing);
    expect(tester.widget<PopScope>(find.byType(PopScope)).canPop, isFalse);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('subscription-screen')), findsOneWidget);
    await _capturePreview(tester, 'subscription-expired-light');
    expect(tester.takeException(), isNull);
  });

  testWidgets('subscription is first in Settings and opens its own page', (
    tester,
  ) async {
    final app = (await tester.runAsync(() => boot()))!;
    await mount(tester, app, settings: true);
    final entry = find.byKey(const ValueKey('settings-subscription-entry'));
    expect(entry.hitTestable(), findsOneWidget);
    expect(find.text('فعال‌سازی اشتراک'), findsOneWidget);
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('subscription-screen')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('subscription-back')));
    await tester.pumpAndSettle();
    expect(entry.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('small dark screen supports large text through checkout', (
    tester,
  ) async {
    final app = (await tester.runAsync(() => boot()))!;
    await mount(tester, app, dark: true, size: const Size(320, 700), scale: 2);
    expect(tester.takeException(), isNull);
    await _capturePreview(tester, 'subscription-large-text-dark');
    for (final plan in ['monthly', 'quarterly', 'halfYear', 'yearly']) {
      await reveal(tester, 'subscription-plan-$plan');
      expect(tester.takeException(), isNull);
    }
    await reveal(tester, 'subscription-restore');
    expect(tester.takeException(), isNull);
    await _capturePreview(tester, 'subscription-checkout-large-text-dark');
  });

  testWidgets(
    'configured checkout buys the selected plan and preserves canceled access',
    (tester) async {
      final billing = _FakeBilling();
      final app = (await tester.runAsync(() async {
        final access = await SubscriptionAccess.boot(
          store: SubscriptionStore(directory: temporaryDirectory),
          billing: billing,
          resolvePlan: (id) {
            for (final plan in SubscriptionPlan.values) {
              if (plan.id == id) return plan;
            }
            return null;
          },
        );
        await access.refreshBilling();
        return state = await AppState.boot(subscription: access);
      }))!;
      final access = app.subscription;
      await mount(tester, app);
      await reveal(tester, 'subscription-plan-quarterly');
      expect(find.text('۳۹۹٬۰۰۰ تومان از بازار'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('subscription-plan-quarterly')),
      );
      await tester.tap(find.byKey(const ValueKey('subscription-buy-bottom')));
      await tester.pumpAndSettle();
      expect(billing.selectedPlan, SubscriptionPlan.quarterly);
      expect(access.operationOutcome, contains('لغو شد'));
      expect(find.text(access.operationOutcome!), findsOneWidget);
      expect(access.canAccess, isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'configured sticky checkout supports large text and pending purchase retries',
    (tester) async {
      final billing = _FakeBilling();
      final app = (await tester.runAsync(() async {
        final access = await SubscriptionAccess.boot(
          store: SubscriptionStore(directory: temporaryDirectory),
          billing: billing,
          resolvePlan: (id) {
            for (final plan in SubscriptionPlan.values) {
              if (plan.id == id) return plan;
            }
            return null;
          },
        );
        await access.refreshBilling();
        return state = await AppState.boot(subscription: access);
      }))!;
      final access = app.subscription;
      final buy = find.byKey(const ValueKey('subscription-buy-bottom'));
      await mount(
        tester,
        app,
        dark: true,
        size: const Size(320, 700),
        scale: 2,
      );
      expect(buy.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);

      final canceledPurchase = Completer<BazaarPurchase?>();
      billing.purchaseResult = canceledPurchase.future;
      await tester.tap(buy);
      await tester.pump();
      expect(access.isBusy, isTrue);
      expect(tester.widget<FilledButton>(buy).onPressed, isNull);
      expect(
        find.descendant(
          of: buy,
          matching: find.byType(CircularProgressIndicator),
        ),
        findsOneWidget,
      );
      expect(access.canAccess, isTrue);
      expect(tester.takeException(), isNull);
      canceledPurchase.complete(null);
      await tester.pumpAndSettle();
      expect(access.isBusy, isFalse);
      expect(access.operationOutcome, contains('لغو شد'));
      expect(tester.widget<FilledButton>(buy).onPressed, isNotNull);

      final failedPurchase = Completer<BazaarPurchase?>();
      billing.purchaseResult = failedPurchase.future;
      await tester.tap(buy);
      await tester.pump();
      expect(access.operationOutcome, isNull);
      failedPurchase.completeError(
        const BillingException('UNAVAILABLE', 'ارتباط با بازار برقرار نشد.'),
      );
      await tester.pumpAndSettle();
      expect(access.isBusy, isFalse);
      expect(access.error, 'ارتباط با بازار برقرار نشد.');
      expect(find.text(access.error!), findsOneWidget);
      expect(tester.widget<FilledButton>(buy).onPressed, isNotNull);
      expect(access.canAccess, isTrue);
      expect(tester.takeException(), isNull);
    },
  );
}

class _FakeBilling implements BazaarBilling {
  SubscriptionPlan? selectedPlan;
  Future<BazaarPurchase?>? purchaseResult;

  @override
  bool get configured => true;

  @override
  Future<List<BazaarProduct>> loadProducts() async => [
    for (final plan in SubscriptionPlan.values)
      BazaarProduct(
        productId: plan.id,
        title: plan.titleFa,
        description: '',
        price: plan == SubscriptionPlan.quarterly
            ? '۳۹۹٬۰۰۰ تومان از بازار'
            : '${plan.priceToman} تومان از بازار',
      ),
  ];

  @override
  Future<BazaarPurchase?> purchase(SubscriptionPlan plan) async {
    selectedPlan = plan;
    final pending = purchaseResult;
    return pending == null ? null : await pending;
  }

  @override
  Future<List<BazaarPurchase>> restore() async => [];

  @override
  Future<bool> verifyCached(BazaarPurchase receipt) async => false;

  @override
  Future<BazaarTrialInfo> checkTrial() async =>
      const BazaarTrialInfo(isAvailable: false, periodDays: 0);

  @override
  Future<void> dispose() async {}
}
