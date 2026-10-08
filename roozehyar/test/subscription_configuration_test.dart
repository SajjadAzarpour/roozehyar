import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/core/bazaar_billing.dart';
import 'package:roozehyar/data/subscription_store.dart';
import 'package:roozehyar/domain/subscription/subscription_access.dart';
import 'package:roozehyar/domain/subscription/subscription_plan.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const rawIds = {
    SubscriptionPlan.monthly: String.fromEnvironment(
      'BAZAAR_MONTHLY_PRODUCT_ID',
    ),
    SubscriptionPlan.quarterly: String.fromEnvironment(
      'BAZAAR_QUARTERLY_PRODUCT_ID',
    ),
    SubscriptionPlan.halfYear: String.fromEnvironment(
      'BAZAAR_HALF_YEAR_PRODUCT_ID',
    ),
    SubscriptionPlan.yearly: String.fromEnvironment('BAZAAR_YEARLY_PRODUCT_ID'),
  };

  test('configured product lookup matches canonical checkout IDs', () {
    for (final plan in SubscriptionPlan.values) {
      final canonical = rawIds[plan]!.trim();
      expect(plan.productId, canonical);
      if (canonical.isEmpty) continue;
      expect(SubscriptionPlan.fromProductId(canonical), plan);
      // Signed receipt IDs must remain exact; only configuration is normalized.
      expect(SubscriptionPlan.fromProductId(' $canonical '), isNull);
    }
    expect(SubscriptionPlan.fromProductId(''), isNull);
  });

  test(
    'default access resolver accepts purchases for configured IDs',
    () async {
      const channel = MethodChannel('test.fastino/configured_billing');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final calls = <MethodCall>[];
      final directory = Directory.systemTemp.createTempSync(
        'fastino_billing_configuration_',
      );
      var now = DateTime.utc(2026, 10, 8, 12);
      SubscriptionAccess? access;
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        if (call.method == 'purchase') {
          final productId = (call.arguments as Map)['productId'] as String;
          return BazaarPurchase(
            productId: productId,
            purchaseTimeUtc: now,
            purchaseToken: 'mock-token-$productId',
            originalJson: 'mock-native-verified-receipt-$productId',
            dataSignature: 'mock-native-signature',
            verified: true,
            isTrial: false,
          ).toJson();
        }
        if (call.method == 'verifyCached') return true;
        return null;
      });
      try {
        final billing = PlatformBazaarBilling(
          channel: channel,
          rsaPublicKey: 'mock-public-key',
        );
        // Deliberately keep the production default plan resolver.
        access = await SubscriptionAccess.boot(
          store: SubscriptionStore(directory: directory),
          billing: billing,
          now: () => now,
        );
        now = now.add(const Duration(days: 31));
        access.refreshClock();
        expect(access.isLocked, isTrue);

        if (!billing.configured) {
          await access.buy(SubscriptionPlan.monthly);
          expect(access.isLocked, isTrue);
          expect(access.error, isNotNull);
          expect(calls, isEmpty);
        } else {
          for (final plan in SubscriptionPlan.values) {
            await access.buy(plan);
            expect(access.error, isNull);
            expect(access.hasActiveSubscription, isTrue);
            expect(access.activePlan, plan);
            final purchase = calls.lastWhere(
              (call) => call.method == 'purchase',
            );
            expect(
              (purchase.arguments as Map)['productId'],
              rawIds[plan]!.trim(),
            );
          }
          final configured = calls.singleWhere(
            (call) => call.method == 'configure',
          );
          expect(
            (configured.arguments as Map)['productIds'],
            SubscriptionPlan.values
                .map((plan) => rawIds[plan]!.trim())
                .toList(),
          );
        }
      } finally {
        if (access != null) {
          access.dispose();
          await access.flush();
        }
        messenger.setMockMethodCallHandler(channel, null);
        debugDefaultTargetPlatformOverride = null;
        directory.deleteSync(recursive: true);
      }
    },
  );
}
