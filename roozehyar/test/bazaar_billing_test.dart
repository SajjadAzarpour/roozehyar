import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/core/bazaar_billing.dart';
import 'package:roozehyar/domain/subscription/subscription_plan.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('test.roozehyar/billing');
  final calls = <MethodCall>[];
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final ids = {
    for (final plan in SubscriptionPlan.values) plan: 'paid_${plan.id}',
  };
  final receipt = BazaarPurchase(
    productId: ids[SubscriptionPlan.monthly]!,
    purchaseTimeUtc: DateTime.utc(2026, 10, 8, 12),
    purchaseToken: 'purchase-token',
    originalJson: 'signed-original-json',
    dataSignature: 'rsa-signature',
    verified: true,
    isTrial: false,
  );

  PlatformBazaarBilling gateway({String key = 'public-key'}) =>
      PlatformBazaarBilling(
        channel: channel,
        rsaPublicKey: key,
        productIds: ids,
      );

  setUp(() {
    calls.clear();
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return switch (call.method) {
        'configure' => null,
        'restore' => [receipt.toJson()],
        'purchase' => receipt.toJson(),
        'loadProducts' => [
          {
            'productId': ids[SubscriptionPlan.monthly],
            'title': 'شروع',
            'description': 'دسترسی کامل',
            'price': '۱۴۹٬۰۰۰ تومان',
          },
        ],
        'verifyCached' => true,
        'checkTrial' => {'isAvailable': false, 'periodDays': 0},
        _ => null,
      };
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    debugDefaultTargetPlatformOverride = null;
  });

  test('four offered durations retain the approved prices', () {
    expect(SubscriptionPlan.values.map((p) => p.months), [1, 3, 6, 12]);
    expect(SubscriptionPlan.values.map((p) => p.priceToman), [
      149000,
      399000,
      699000,
      1199000,
    ]);
    expect(SubscriptionPlan.fromProductId(''), isNull);
  });

  test('unconfigured purchases stop before opening a native flow', () async {
    final billing = gateway(key: '');
    expect(billing.configured, isFalse);
    await expectLater(
      billing.purchase(SubscriptionPlan.monthly),
      throwsA(
        isA<BillingException>().having(
          (error) => error.code,
          'code',
          'NOT_CONFIGURED',
        ),
      ),
    );
    expect(calls, isEmpty);
  });

  test('duplicate or missing product IDs do not enable checkout', () {
    final duplicate = Map<SubscriptionPlan, String>.from(ids);
    duplicate[SubscriptionPlan.yearly] = duplicate[SubscriptionPlan.monthly]!;
    expect(
      PlatformBazaarBilling(
        channel: channel,
        rsaPublicKey: 'key',
        productIds: duplicate,
      ).configured,
      isFalse,
    );
    duplicate.remove(SubscriptionPlan.yearly);
    expect(
      PlatformBazaarBilling(
        channel: channel,
        rsaPublicKey: 'key',
        productIds: duplicate,
      ).configured,
      isFalse,
    );
  });

  test('an explicitly blank product ID never opens checkout', () async {
    final productIds = {
      for (final plan in SubscriptionPlan.values) plan: plan.productId,
      SubscriptionPlan.monthly: '',
    };
    final billing = PlatformBazaarBilling(
      channel: channel,
      rsaPublicKey: 'public-key',
      productIds: productIds,
    );
    expect(billing.configured, isFalse);
    await expectLater(
      billing.purchase(SubscriptionPlan.monthly),
      throwsA(
        isA<BillingException>().having(
          (error) => error.code,
          'code',
          'NOT_CONFIGURED',
        ),
      ),
    );
    expect(calls, isEmpty);
  });

  test(
    'connect once and retain Bazaar formatted prices and signed receipts',
    () async {
      final billing = gateway();
      final products = await billing.loadProducts();
      final purchases = await billing.restore();
      final bought = await billing.purchase(SubscriptionPlan.monthly);
      expect(calls.where((call) => call.method == 'configure'), hasLength(1));
      expect(products.single.price, '۱۴۹٬۰۰۰ تومان');
      expect(purchases.single.originalJson, receipt.originalJson);
      expect(purchases.single.dataSignature, receipt.dataSignature);
      expect(bought!.purchaseTimeUtc, receipt.purchaseTimeUtc);
      expect(bought.isTrial, isFalse);
      final request = calls.last.arguments as Map;
      expect(request['productId'], ids[SubscriptionPlan.monthly]);
      final configuration = calls.singleWhere(
        (call) => call.method == 'configure',
      );
      expect((configuration.arguments as Map)['rsaPublicKey'], 'public-key');
      expect(
        (configuration.arguments as Map)['productIds'],
        SubscriptionPlan.values.map((plan) => ids[plan]).toList(),
      );
    },
  );

  test(
    'cancellation is null and never masquerades as a verified purchase',
    () async {
      messenger.setMockMethodCallHandler(channel, (call) async => null);
      expect(await gateway().purchase(SubscriptionPlan.yearly), isNull);
    },
  );

  test(
    'cached receipts are RSA checked without connecting to Bazaar',
    () async {
      expect(await gateway().verifyCached(receipt), isTrue);
      expect(calls.map((call) => call.method), ['verifyCached']);
      final args = calls.single.arguments as Map;
      expect((args['receipt'] as Map)['originalJson'], receipt.originalJson);
      expect((args['receipt'] as Map)['dataSignature'], receipt.dataSignature);
    },
  );

  test('cache verification errors fail closed', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      throw PlatformException(code: 'INVALID_RECEIPT');
    });
    expect(await gateway().verifyCached(receipt), isFalse);
  });

  test('a disconnected billing service is configured again on retry', () async {
    var restores = 0;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (call.method == 'restore') {
        restores++;
        if (restores == 1) {
          throw PlatformException(code: 'DISCONNECTED');
        }
        return [receipt.toJson()];
      }
      return null;
    });
    final billing = gateway();
    await expectLater(billing.restore(), throwsA(isA<BillingException>()));
    expect(await billing.restore(), hasLength(1));
    expect(calls.where((call) => call.method == 'configure'), hasLength(2));
  });

  test(
    'trial eligibility is exposed without starting another free period',
    () async {
      final trial = await gateway().checkTrial();
      expect(trial.isAvailable, isFalse);
      expect(trial.periodDays, 0);
      expect(calls.where((call) => call.method == 'purchase'), isEmpty);
    },
  );

  test('receipt JSON preserves UTC time without adding an expiry', () {
    final restored = BazaarPurchase.fromJson(receipt.toJson());
    expect(restored.purchaseTimeUtc.isUtc, isTrue);
    expect(restored.purchaseTimeUtc, receipt.purchaseTimeUtc);
    expect(restored.expiresAtUtc, isNull);
    expect(restored.toJson().containsKey('expiresAtUtc'), isFalse);
  });

  test('a timed-out query reconnects before the next attempt', () async {
    var queried = false;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (call.method == 'loadProducts') {
        if (!queried) {
          queried = true;
          throw PlatformException(code: 'TIMEOUT');
        }
        return <dynamic>[];
      }
      return null;
    });
    final billing = gateway();
    await expectLater(billing.loadProducts(), throwsA(isA<BillingException>()));
    expect(await billing.loadProducts(), isEmpty);
    expect(calls.where((call) => call.method == 'configure'), hasLength(2));
  });
}
