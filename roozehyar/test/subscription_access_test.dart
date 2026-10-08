import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/core/bazaar_billing.dart';
import 'package:roozehyar/data/models.dart';
import 'package:roozehyar/data/store.dart';
import 'package:roozehyar/data/subscription_store.dart';
import 'package:roozehyar/domain/subscription/subscription_access.dart';
import 'package:roozehyar/domain/subscription/subscription_plan.dart';

class _Billing implements BazaarBilling {
  _Billing({this.configured = true});
  @override
  final bool configured;
  List<BazaarPurchase> receipts = [];
  List<BazaarProduct> products = [];
  BazaarPurchase? nextPurchase;
  Object? purchaseError;
  Object? restoreError;
  int purchaseCalls = 0;

  @override
  Future<List<BazaarProduct>> loadProducts() async => products;
  @override
  Future<List<BazaarPurchase>> restore() async {
    if (restoreError != null) throw restoreError!;
    return receipts;
  }

  @override
  Future<BazaarPurchase?> purchase(SubscriptionPlan plan) async {
    purchaseCalls++;
    if (purchaseError != null) throw purchaseError!;
    return nextPurchase;
  }

  @override
  Future<bool> verifyCached(BazaarPurchase receipt) async {
    final signed = jsonDecode(receipt.originalJson) as Map<String, dynamic>;
    return receipt.verified &&
        receipt.dataSignature == _testSignature(receipt.originalJson) &&
        signed['productId'] == receipt.productId &&
        signed['purchaseToken'] == receipt.purchaseToken &&
        signed['purchaseTime'] ==
            receipt.purchaseTimeUtc.millisecondsSinceEpoch;
  }

  @override
  Future<BazaarTrialInfo> checkTrial() async =>
      const BazaarTrialInfo(isAvailable: false, periodDays: 0);
  @override
  Future<void> dispose() async {}
}

String _testSignature(String original) =>
    'signed:${base64.encode(utf8.encode(original))}';

BazaarPurchase _receipt(
  SubscriptionPlan plan,
  DateTime time, {
  String token = 'token',
  bool verified = true,
  String signature = 'signed',
  bool? isTrial = false,
  DateTime? expiresAt,
  String state = 'PURCHASED',
  String? productId,
}) {
  final original = jsonEncode({
    'productId': productId ?? plan.id,
    'purchaseTime': time.millisecondsSinceEpoch,
    'purchaseToken': token,
  });
  return BazaarPurchase(
    productId: productId ?? plan.id,
    purchaseTimeUtc: time,
    purchaseToken: token,
    originalJson: original,
    dataSignature: signature == 'signed' ? _testSignature(original) : signature,
    verified: verified,
    isTrial: isTrial,
    expiresAtUtc: expiresAt,
    purchaseState: state,
  );
}

SubscriptionPlan? _resolvePlan(String id) {
  for (final plan in SubscriptionPlan.values) {
    if (plan.id == id) return plan;
  }
  return null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  late DateTime now;
  late _Billing billing;
  final controllers = <SubscriptionAccess>[];

  Future<SubscriptionAccess> boot({_Billing? gateway}) async {
    final access = await SubscriptionAccess.boot(
      store: SubscriptionStore(directory: directory),
      billing: gateway ?? billing,
      now: () => now,
      resolvePlan: _resolvePlan,
    );
    controllers.add(access);
    return access;
  }

  setUp(() {
    directory = Directory.systemTemp.createTempSync('fastino_subscription_');
    Store.dirOverride = directory;
    now = DateTime.utc(2026, 10, 8, 10);
    billing = _Billing();
  });
  tearDown(() async {
    for (final access in controllers) {
      access.dispose();
      await access.flush();
    }
    controllers.clear();
    Store.dirOverride = null;
    if (directory.existsSync()) directory.deleteSync(recursive: true);
  });

  test('first launch immediately saves exactly one 30-day trial', () async {
    final access = await boot();
    expect(access.canAccess, isTrue);
    expect(access.isTrial, isTrue);
    expect(access.trialStartedAt, now);
    expect(access.trialEndsAt, now.add(const Duration(days: 30)));
    expect(
      File(
        '${directory.path}/roozehyar.subscription.anchor.v1.json',
      ).existsSync(),
      isTrue,
    );
    expect(
      File('${directory.path}/roozehyar.data.v1.json').existsSync(),
      isFalse,
    );
  });

  test('trial ends at 30 days, including the exact boundary', () async {
    final access = await boot();
    final firstLaunch = now;
    now = firstLaunch
        .add(const Duration(days: 30))
        .subtract(const Duration(seconds: 1));
    access.refreshClock();
    expect(access.canAccess, isTrue);
    now = firstLaunch.add(const Duration(days: 30));
    access.refreshClock();
    expect(access.isLocked, isTrue);
    expect(access.trialRemaining, Duration.zero);
  });

  test(
    'a saved first launch from the old policy keeps only the original 30-day window',
    () async {
      final firstLaunch = now;
      now = firstLaunch.add(const Duration(days: 10));
      // These are the version-1 files written by the former three-day policy.
      // Expiry was calculated by the app; no trial restart or schema migration
      // is needed when an already-expired user updates during the first month.
      final original = {
        'version': 1,
        'firstLaunchUtc': firstLaunch.toIso8601String(),
        'lastSeenUtc': now.toIso8601String(),
        'trialBlocked': false,
      };
      await File(
        '${directory.path}/roozehyar.subscription.anchor.v1.json',
      ).writeAsString(jsonEncode(original));
      await File(
        '${directory.path}/roozehyar.subscription.v1.json',
      ).writeAsString(jsonEncode({...original, 'receipts': []}));

      final updated = await boot();
      expect(updated.trialStartedAt, firstLaunch);
      expect(updated.trialEndsAt, DateTime.utc(2026, 11, 7, 10));
      expect(updated.isTrial, isTrue);
      expect(updated.trialEndsAt.difference(now), const Duration(days: 20));
      expect(
        updated.trialRemaining,
        lessThanOrEqualTo(const Duration(days: 20)),
      );
      expect(
        updated.trialRemaining,
        greaterThan(const Duration(days: 20) - const Duration(seconds: 1)),
      );
      await updated.flush();

      now = firstLaunch.add(const Duration(days: 30));
      final reloaded = await boot();
      expect(reloaded.trialStartedAt, firstLaunch);
      expect(reloaded.isLocked, isTrue);
      expect(reloaded.trialRemaining, Duration.zero);
    },
  );

  test(
    'extending the trial does not unblock a tampered saved install',
    () async {
      final firstLaunch = now;
      now = firstLaunch.add(const Duration(days: 10));
      await SubscriptionStore(directory: directory).save(
        SubscriptionSnapshot(
          firstLaunchUtc: firstLaunch,
          lastSeenUtc: now,
          trialBlocked: true,
        ),
      );
      final reloaded = await boot();
      expect(reloaded.trialStartedAt, firstLaunch);
      expect(reloaded.isLocked, isTrue);
      expect(reloaded.trialRemaining, Duration.zero);
    },
  );

  test('relaunch cannot start another trial', () async {
    final first = await boot();
    final start = first.trialStartedAt;
    now = now.add(const Duration(days: 31));
    first.refreshClock();
    await first.flush();
    final second = await boot();
    expect(second.trialStartedAt, start);
    expect(second.isLocked, isTrue);
  });

  test('profile erase keeps first launch instead of renewing trial', () async {
    final access = await boot();
    await Store().save(AppData.initial());
    await Store().eraseAll();
    now = now.add(const Duration(days: 31));
    final reloaded = await boot();
    expect(reloaded.trialStartedAt, access.trialStartedAt);
    expect(reloaded.isLocked, isTrue);
  });

  test('profile erase also preserves a verified paid subscription', () async {
    final access = await boot();
    billing.nextPurchase = _receipt(SubscriptionPlan.quarterly, now);
    await access.buy(SubscriptionPlan.quarterly);
    await Store().save(AppData.initial());
    await Store().eraseAll();
    now = now.add(const Duration(days: 10));
    final reloaded = await boot();
    expect(reloaded.activePlan, SubscriptionPlan.quarterly);
    expect(reloaded.expiresAt, access.expiresAt);
  });

  test(
    'default store pins its directory before another controller starts',
    () async {
      final store = SubscriptionStore();
      final snapshot = await store.loadOrCreate(now);
      final other = Directory.systemTemp.createTempSync('fastino_other_store_');
      try {
        Store.dirOverride = other;
        await store.save(
          snapshot.copyWith(lastSeenUtc: now.add(const Duration(days: 1))),
        );
        expect(
          File('${other.path}/roozehyar.subscription.v1.json').existsSync(),
          isFalse,
        );
        final saved = SubscriptionSnapshot.fromJson(
          jsonDecode(
            await File(
              '${directory.path}/roozehyar.subscription.v1.json',
            ).readAsString(),
          ),
        );
        expect(saved!.lastSeenUtc, now.add(const Duration(days: 1)));
      } finally {
        Store.dirOverride = directory;
        other.deleteSync(recursive: true);
      }
    },
  );

  test(
    'save does not recreate an externally removed storage directory',
    () async {
      final store = SubscriptionStore(directory: directory);
      final snapshot = await store.loadOrCreate(now);
      directory.deleteSync(recursive: true);
      await expectLater(
        store.save(snapshot),
        throwsA(isA<FileSystemException>()),
      );
      expect(directory.existsSync(), isFalse);
    },
  );

  test(
    'disposing a settled controller creates no new pending file write',
    () async {
      final access = await boot();
      await access.flush();
      directory.deleteSync(recursive: true);
      access.dispose();
      await access.flush();
      expect(directory.existsSync(), isFalse);
    },
  );

  test(
    'an idle persistence queue releases its previous scheduling zone',
    () async {
      final store = SubscriptionStore(directory: directory);
      var oldZoneClosed = false;
      var callsIntoClosedZone = 0;
      final snapshot = await runZoned(
        () => store.loadOrCreate(now),
        zoneSpecification: ZoneSpecification(
          scheduleMicrotask: (self, parent, zone, callback) {
            if (oldZoneClosed) {
              callsIntoClosedZone++;
              return;
            }
            parent.scheduleMicrotask(zone, callback);
          },
        ),
      );
      // Drain the completed operation's tail before closing its scheduling zone.
      await Future<void>.delayed(Duration.zero);
      oldZoneClosed = true;
      await store
          .save(
            snapshot.copyWith(lastSeenUtc: now.add(const Duration(days: 1))),
          )
          .timeout(const Duration(seconds: 2));
      expect(callsIntoClosedZone, 0);
    },
  );

  test('one corrupt subscription file recovers the original anchor', () async {
    final access = await boot();
    await File(
      '${directory.path}/roozehyar.subscription.v1.json',
    ).writeAsString('{broken');
    now = now.add(const Duration(days: 1));
    final reloaded = await boot();
    expect(reloaded.trialEndsAt, access.trialEndsAt);
    expect(reloaded.isTrial, isTrue);
  });

  test('both corrupt files fail closed instead of renewing trial', () async {
    await boot();
    for (final name in [
      'roozehyar.subscription.v1.json',
      'roozehyar.subscription.anchor.v1.json',
    ]) {
      await File('${directory.path}/$name').writeAsString('{broken');
    }
    final reloaded = await boot();
    expect(reloaded.isLocked, isTrue);
    expect(reloaded.trialRemaining, Duration.zero);
  });

  test('moving wall clock backward never increases remaining trial', () async {
    final access = await boot();
    now = now.add(const Duration(days: 2));
    access.refreshClock();
    final before = access.trialRemaining;
    now = now.subtract(const Duration(hours: 1));
    access.refreshClock();
    expect(access.trialRemaining, lessThanOrEqualTo(before));
    expect(access.isLocked, isTrue);
    expect(access.statusMessage, contains('ساعت'));
  });

  test('clock rollback remains detected on a later launch', () async {
    final access = await boot();
    now = now.add(const Duration(days: 2));
    access.refreshClock();
    await access.flush();
    now = now.subtract(const Duration(days: 1));
    final reloaded = await boot();
    expect(reloaded.isLocked, isTrue);
    now = now.add(const Duration(days: 1, minutes: 1));
    reloaded.refreshClock();
    expect(reloaded.isTrial, isTrue);
  });

  test(
    'unconfigured billing grants no paid access and starts no checkout',
    () async {
      billing = _Billing(configured: false);
      final access = await boot();
      now = now.add(const Duration(days: 31));
      access.refreshClock();
      await access.buy(SubscriptionPlan.monthly);
      expect(billing.purchaseCalls, 0);
      expect(access.isLocked, isTrue);
      expect(access.error, isNotNull);
    },
  );

  test('paid purchase is available during the introductory period', () async {
    final access = await boot();
    billing.nextPurchase = _receipt(SubscriptionPlan.monthly, now);
    await access.buy(SubscriptionPlan.monthly);
    expect(access.hasActiveSubscription, isTrue);
    expect(access.isTrial, isFalse);
    expect(access.activePlan, SubscriptionPlan.monthly);
    expect(access.expiresAt, DateTime.utc(2026, 11, 8, 10));
  });

  test('a market trial never extends the original free period', () async {
    final access = await boot();
    now = now.add(const Duration(days: 31));
    access.refreshClock();
    billing.nextPurchase = _receipt(
      SubscriptionPlan.monthly,
      now,
      isTrial: true,
    );
    await access.buy(SubscriptionPlan.monthly);
    expect(access.isLocked, isTrue);
    expect(access.error, contains('رایگان'));
  });

  test('an unclassified receipt is not proof of a paid subscription', () async {
    final access = await boot();
    now = now.add(const Duration(days: 31));
    access.refreshClock();
    billing.nextPurchase = _receipt(
      SubscriptionPlan.monthly,
      now,
      isTrial: null,
    );
    await access.buy(SubscriptionPlan.monthly);
    expect(access.hasActiveSubscription, isFalse);
  });

  test('unsigned, canceled, and unrelated receipts never unlock app', () async {
    final access = await boot();
    now = now.add(const Duration(days: 31));
    access.refreshClock();
    for (final receipt in [
      _receipt(SubscriptionPlan.monthly, now, signature: 'forged'),
      _receipt(SubscriptionPlan.monthly, now, verified: false),
      _receipt(SubscriptionPlan.monthly, now, state: 'CANCELED'),
      _receipt(SubscriptionPlan.monthly, now, productId: 'unrelated'),
    ]) {
      billing.nextPurchase = receipt;
      await access.buy(SubscriptionPlan.monthly);
      expect(access.isLocked, isTrue);
    }
  });

  test('purchase cancellation preserves the active subscription', () async {
    final access = await boot();
    billing.nextPurchase = _receipt(SubscriptionPlan.monthly, now);
    await access.buy(SubscriptionPlan.monthly);
    final expiry = access.expiresAt;
    billing.nextPurchase = null;
    await access.buy(SubscriptionPlan.yearly);
    expect(access.activePlan, SubscriptionPlan.monthly);
    expect(access.expiresAt, expiry);
    expect(access.operationOutcome, contains('لغو'));
  });

  test('failed upgrade preserves active purchase and expiry', () async {
    final access = await boot();
    billing.nextPurchase = _receipt(SubscriptionPlan.monthly, now);
    await access.buy(SubscriptionPlan.monthly);
    final expiry = access.expiresAt;
    billing.purchaseError = const BillingException('FAILED', 'خرید انجام نشد');
    await access.buy(SubscriptionPlan.yearly);
    expect(access.activePlan, SubscriptionPlan.monthly);
    expect(access.expiresAt, expiry);
    expect(access.error, 'خرید انجام نشد');
  });

  test(
    'upgrade activates the new duration without restarting free trial',
    () async {
      final access = await boot();
      final trialEnd = access.trialEndsAt;
      billing.nextPurchase = _receipt(SubscriptionPlan.monthly, now);
      await access.buy(SubscriptionPlan.monthly);
      now = now.add(const Duration(days: 10));
      billing.nextPurchase = _receipt(
        SubscriptionPlan.yearly,
        now,
        token: 'upgrade',
      );
      await access.buy(SubscriptionPlan.yearly);
      expect(access.activePlan, SubscriptionPlan.yearly);
      expect(access.expiresAt, DateTime.utc(2027, 10, 18, 10));
      expect(access.trialEndsAt, trialEnd);
    },
  );

  test(
    'buying a shorter period cannot shorten existing longer access',
    () async {
      final access = await boot();
      billing.nextPurchase = _receipt(
        SubscriptionPlan.yearly,
        now,
        token: 'year',
      );
      await access.buy(SubscriptionPlan.yearly);
      final expiry = access.expiresAt;
      now = now.add(const Duration(days: 10));
      billing.nextPurchase = _receipt(
        SubscriptionPlan.monthly,
        now,
        token: 'month',
      );
      await access.buy(SubscriptionPlan.monthly);
      expect(access.activePlan, SubscriptionPlan.yearly);
      expect(access.expiresAt, expiry);
    },
  );

  test('replayed purchase callback never extends expiry', () async {
    final access = await boot();
    billing.nextPurchase = _receipt(SubscriptionPlan.monthly, now);
    await access.buy(SubscriptionPlan.monthly);
    final expiry = access.expiresAt;
    now = now.add(const Duration(days: 10));
    await access.buy(SubscriptionPlan.monthly);
    expect(access.expiresAt, expiry);
  });

  test(
    'restoring the same signed receipt cannot move its original expiry',
    () async {
      final access = await boot();
      billing.nextPurchase = _receipt(SubscriptionPlan.monthly, now);
      await access.buy(SubscriptionPlan.monthly);
      final expiry = access.expiresAt;
      now = now.add(const Duration(days: 10));
      billing.receipts = [billing.nextPurchase!];
      await access.restorePurchases();
      expect(access.expiresAt, expiry);
    },
  );

  test(
    'genuinely signed renewal can reuse its token for a later period',
    () async {
      final access = await boot();
      billing.nextPurchase = _receipt(SubscriptionPlan.monthly, now);
      await access.buy(SubscriptionPlan.monthly);
      final firstReceipt = billing.nextPurchase!;
      now = now.add(const Duration(days: 32));
      billing.nextPurchase = _receipt(SubscriptionPlan.monthly, now);
      expect(
        billing.nextPurchase!.dataSignature,
        isNot(firstReceipt.dataSignature),
      );
      await access.buy(SubscriptionPlan.monthly);
      expect(access.expiresAt, DateTime.utc(2026, 12, 9, 10));
      expect(access.hasActiveSubscription, isTrue);
    },
  );

  test(
    'an old restored receipt cannot roll back a newer signed renewal',
    () async {
      final access = await boot();
      final oldReceipt = _receipt(SubscriptionPlan.monthly, now);
      billing.nextPurchase = oldReceipt;
      await access.buy(SubscriptionPlan.monthly);
      now = now.add(const Duration(days: 32));
      final renewed = _receipt(SubscriptionPlan.monthly, now);
      billing.receipts = [renewed];
      await access.restorePurchases();
      final renewedExpiry = access.expiresAt;
      billing.receipts = [oldReceipt];
      await access.restorePurchases();
      expect(access.expiresAt, renewedExpiry);
      expect(access.hasActiveSubscription, isTrue);
      await access.flush();
      final reloaded = await boot();
      expect(reloaded.expiresAt, renewedExpiry);
    },
  );

  test(
    'an edited purchase timestamp cannot renew its signed receipt',
    () async {
      final access = await boot();
      final original = _receipt(SubscriptionPlan.monthly, now);
      billing.nextPurchase = original;
      await access.buy(SubscriptionPlan.monthly);
      final expiry = access.expiresAt;
      now = now.add(const Duration(days: 10));
      billing.nextPurchase = BazaarPurchase(
        productId: original.productId,
        purchaseTimeUtc: now,
        purchaseToken: original.purchaseToken,
        originalJson: original.originalJson,
        dataSignature: original.dataSignature,
        verified: true,
        isTrial: false,
      );
      await access.buy(SubscriptionPlan.monthly);
      expect(access.expiresAt, expiry);
      expect(access.error, isNotNull);
    },
  );

  test(
    'a token cannot switch to a different product even with new proof',
    () async {
      final access = await boot();
      billing.nextPurchase = _receipt(SubscriptionPlan.monthly, now);
      await access.buy(SubscriptionPlan.monthly);
      final expiry = access.expiresAt;
      now = now.add(const Duration(days: 10));
      billing.nextPurchase = _receipt(SubscriptionPlan.yearly, now);
      await access.buy(SubscriptionPlan.yearly);
      expect(access.activePlan, SubscriptionPlan.monthly);
      expect(access.expiresAt, expiry);
      expect(access.error, contains('هماهنگ'));
    },
  );

  test(
    'valid signed cached purchase works after restart without Bazaar',
    () async {
      final access = await boot();
      billing.nextPurchase = _receipt(SubscriptionPlan.quarterly, now);
      await access.buy(SubscriptionPlan.quarterly);
      await access.flush();
      now = now.add(const Duration(days: 10));
      billing.restoreError = const BillingException(
        'OFFLINE',
        'بازار در دسترس نیست',
      );
      final reloaded = await boot();
      await reloaded.restorePurchases();
      expect(reloaded.activePlan, SubscriptionPlan.quarterly);
      expect(reloaded.canAccess, isTrue);
    },
  );

  test(
    'successful empty inventory revokes paid access after original trial',
    () async {
      final access = await boot();
      billing.nextPurchase = _receipt(SubscriptionPlan.monthly, now);
      await access.buy(SubscriptionPlan.monthly);
      now = now.add(const Duration(days: 30));
      access.refreshClock();
      expect(access.hasActiveSubscription, isTrue);
      billing.receipts = [];
      await access.restorePurchases();
      expect(access.isLocked, isTrue);
      expect(access.operationOutcome, contains('پیدا نشد'));
    },
  );

  test(
    'cached signatures are checked again instead of trusting JSON flags',
    () async {
      final access = await boot();
      billing.nextPurchase = _receipt(SubscriptionPlan.monthly, now);
      await access.buy(SubscriptionPlan.monthly);
      await access.flush();
      final file = File('${directory.path}/roozehyar.subscription.v1.json');
      final data =
          jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      (data['receipts'] as List).single['dataSignature'] = 'forged';
      await file.writeAsString(jsonEncode(data));
      now = now.add(const Duration(days: 30));
      final reloaded = await boot();
      expect(reloaded.isLocked, isTrue);
    },
  );

  test('calendar month clamps January 31 to February end', () async {
    now = DateTime.utc(2026, 1, 31, 10);
    final access = await boot();
    billing.nextPurchase = _receipt(SubscriptionPlan.monthly, now);
    await access.buy(SubscriptionPlan.monthly);
    expect(access.expiresAt, DateTime.utc(2026, 2, 28, 10));
    now = DateTime.utc(2026, 2, 28, 10);
    access.refreshClock();
    expect(access.hasActiveSubscription, isFalse);
    expect(access.isTrial, isTrue);
    expect(access.trialEndsAt, DateTime.utc(2026, 3, 2, 10));
    now = DateTime.utc(2026, 3, 2, 10);
    access.refreshClock();
    expect(access.isLocked, isTrue);
  });

  test(
    'a claimed future expiry cannot exceed the signed purchased duration',
    () async {
      final access = await boot();
      billing.nextPurchase = _receipt(
        SubscriptionPlan.monthly,
        now,
        expiresAt: now.add(const Duration(days: 365)),
      );
      await access.buy(SubscriptionPlan.monthly);
      expect(access.expiresAt, DateTime.utc(2026, 11, 8, 10));
    },
  );

  test(
    'signed purchase timestamp anchors access when wall clock is behind',
    () async {
      final access = await boot();
      final marketTime = now.add(const Duration(days: 4));
      billing.nextPurchase = _receipt(SubscriptionPlan.monthly, marketTime);
      await access.buy(SubscriptionPlan.monthly);
      expect(access.currentTimeUtc.isBefore(marketTime), isFalse);
      expect(access.hasActiveSubscription, isTrue);
    },
  );

  test(
    'plan prices use Bazaar formatted price without guessing currency',
    () async {
      final access = await boot();
      billing.products = [
        BazaarProduct(
          productId: SubscriptionPlan.monthly.id,
          title: 'شروع',
          description: '',
          price: '۱٬۴۹۰٬۰۰۰ ریال',
        ),
      ];
      await access.refreshBilling();
      expect(access.productPrices[SubscriptionPlan.monthly], '۱٬۴۹۰٬۰۰۰ ریال');
    },
  );
}
