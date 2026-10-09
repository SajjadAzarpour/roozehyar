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
      defaultValue: 'starter',
    ),
    SubscriptionPlan.quarterly: String.fromEnvironment(
      'BAZAAR_QUARTERLY_PRODUCT_ID',
      defaultValue: 'ritm',
    ),
    SubscriptionPlan.halfYear: String.fromEnvironment(
      'BAZAAR_HALF_YEAR_PRODUCT_ID',
      defaultValue: 'balance',
    ),
    SubscriptionPlan.yearly: String.fromEnvironment(
      'BAZAAR_YEARLY_PRODUCT_ID',
      defaultValue: 'hamrah',
    ),
  };
  const hasOverride = {
    SubscriptionPlan.monthly: bool.hasEnvironment('BAZAAR_MONTHLY_PRODUCT_ID'),
    SubscriptionPlan.quarterly: bool.hasEnvironment(
      'BAZAAR_QUARTERLY_PRODUCT_ID',
    ),
    SubscriptionPlan.halfYear: bool.hasEnvironment(
      'BAZAAR_HALF_YEAR_PRODUCT_ID',
    ),
    SubscriptionPlan.yearly: bool.hasEnvironment('BAZAAR_YEARLY_PRODUCT_ID'),
  };
  const defaultIds = {
    SubscriptionPlan.monthly: 'starter',
    SubscriptionPlan.quarterly: 'ritm',
    SubscriptionPlan.halfYear: 'balance',
    SubscriptionPlan.yearly: 'hamrah',
  };
  const rawPublicKey = String.fromEnvironment(
    'BAZAAR_RSA_PUBLIC_KEY',
    defaultValue: BazaarConfiguration.defaultRsaPublicKey,
  );
  final configured =
      rawPublicKey.trim().isNotEmpty &&
      rawIds.values.every((id) => id.trim().isNotEmpty) &&
      rawIds.values.map((id) => id.trim()).toSet().length == rawIds.length;

  test('default Bazaar products retain the approved durations and mapping', () {
    expect(
      {for (final plan in SubscriptionPlan.values) plan: plan.months},
      {
        SubscriptionPlan.monthly: 1,
        SubscriptionPlan.quarterly: 3,
        SubscriptionPlan.halfYear: 6,
        SubscriptionPlan.yearly: 12,
      },
    );
    for (final plan in SubscriptionPlan.values) {
      if (!hasOverride[plan]!) {
        expect(plan.productId, defaultIds[plan]);
      }
    }
  });

  test('configured product lookup matches canonical checkout IDs', () {
    for (final plan in SubscriptionPlan.values) {
      final canonical = rawIds[plan]!.trim();
      expect(plan.productId, canonical);
      if (canonical.isEmpty) continue;
      final matchingIds = rawIds.values.where((id) => id.trim() == canonical);
      if (matchingIds.length == 1) {
        expect(SubscriptionPlan.fromProductId(canonical), plan);
      }
      // Signed receipt IDs must remain exact; only configuration is normalized.
      expect(SubscriptionPlan.fromProductId(' $canonical '), isNull);
    }
    expect(SubscriptionPlan.fromProductId(''), isNull);
  });

  test('default checkout is configured while empty overrides fail closed', () {
    expect(BazaarConfiguration.rsaPublicKey, rawPublicKey);
    expect(BazaarConfiguration.configured, configured);
    expect(PlatformBazaarBilling().configured, configured);
    if (!const bool.hasEnvironment('BAZAAR_RSA_PUBLIC_KEY') &&
        hasOverride.values.every((override) => !override)) {
      expect(BazaarConfiguration.rsaPublicKey, isNotEmpty);
      expect(BazaarConfiguration.configured, isTrue);
      expect(PlatformBazaarBilling().configured, isTrue);
    }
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
        final billing = PlatformBazaarBilling(channel: channel);
        expect(billing.configured, configured);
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
            expect(
              access.expiresAt,
              DateTime.utc(
                now.year,
                now.month + plan.months,
                now.day,
                now.hour,
              ),
            );
            final purchase = calls.lastWhere(
              (call) => call.method == 'purchase',
            );
            expect(
              (purchase.arguments as Map)['productId'],
              rawIds[plan]!.trim(),
            );
          }
          final configurationCall = calls.singleWhere(
            (call) => call.method == 'configure',
          );
          expect(
            (configurationCall.arguments as Map)['productIds'],
            SubscriptionPlan.values
                .map((plan) => rawIds[plan]!.trim())
                .toList(),
          );
          expect(
            (configurationCall.arguments as Map)['rsaPublicKey'],
            rawPublicKey.trim(),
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
