import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/bazaar_billing.dart';
import '../../data/subscription_store.dart';
import 'subscription_plan.dart';
import 'subscription_policy.dart';

/// One full-access introductory period begins on the first app launch. Bazaar
/// sells four paid products; a market trial receipt cannot restart this period.
class SubscriptionAccess extends ChangeNotifier {
  SubscriptionAccess._({
    required SubscriptionStore store,
    required BazaarBilling billing,
    required DateTime Function() now,
    required SubscriptionPlan? Function(String) resolvePlan,
    required SubscriptionSnapshot snapshot,
  }) : _store = store,
       _billing = billing,
       _now = now,
       _resolvePlan = resolvePlan,
       _snapshot = snapshot,
       _effectiveNow = snapshot.lastSeenUtc,
       _lastPersistedUtc = snapshot.lastSeenUtc {
    _elapsed.start();
    _clockInvalid = _now().toUtc().add(_clockTolerance).isBefore(_effectiveNow);
  }

  static const trialDuration = SubscriptionPolicy.freeTrialDuration;
  static const _clockTolerance = Duration(minutes: 1);

  static Future<SubscriptionAccess> boot({
    SubscriptionStore? store,
    BazaarBilling? billing,
    DateTime Function()? now,
    SubscriptionPlan? Function(String)? resolvePlan,
  }) async {
    final persistence = store ?? SubscriptionStore();
    final gateway = billing ?? PlatformBazaarBilling();
    final clock = now ?? DateTime.now;
    final current = clock().toUtc();
    SubscriptionSnapshot snapshot;
    String? storageError;
    try {
      snapshot = await persistence.loadOrCreate(current);
    } catch (_) {
      // A broken filesystem must not repeatedly grant a new free period.
      snapshot = SubscriptionSnapshot(
        firstLaunchUtc: current.subtract(trialDuration),
        lastSeenUtc: current,
        trialBlocked: true,
      );
      storageError =
          'ذخیره وضعیت اشتراک ممکن نشد؛ فضای خالی دستگاه را بررسی کنید.';
    }
    final access = SubscriptionAccess._(
      store: persistence,
      billing: gateway,
      now: clock,
      resolvePlan: resolvePlan ?? SubscriptionPlan.fromProductId,
      snapshot: snapshot,
    );
    access._error = storageError;
    for (final raw in snapshot.receipts) {
      try {
        final receipt = BazaarPurchase.fromJson(raw);
        if (await gateway.verifyCached(receipt)) {
          access._remember(receipt);
        }
      } catch (_) {
        // Corrupt, unsigned, or unsupported cached purchases grant no access.
      }
    }
    access.refreshClock();
    return access;
  }

  final SubscriptionStore _store;
  final BazaarBilling _billing;
  final DateTime Function() _now;
  final SubscriptionPlan? Function(String) _resolvePlan;
  final Stopwatch _elapsed = Stopwatch();
  Duration _lastElapsed = Duration.zero;
  SubscriptionSnapshot _snapshot;
  DateTime _effectiveNow;
  DateTime _lastPersistedUtc;
  final Map<String, BazaarPurchase> _receipts = {};
  final Map<SubscriptionPlan, String> _productPrices = {};
  Future<void> _pendingSave = Future<void>.value();
  bool _clockInvalid = false;
  bool _busy = false;
  bool _disposed = false;
  String? _error;
  String? _operationOutcome;

  bool get configured => _billing.configured;
  bool get isBusy => _busy;
  String? get error => _error;
  String? get operationOutcome => _operationOutcome;
  DateTime get currentTimeUtc => _effectiveNow;
  DateTime get trialStartedAt => _snapshot.firstLaunchUtc;
  DateTime get trialEndsAt => trialStartedAt.add(trialDuration);
  Map<SubscriptionPlan, String> get productPrices =>
      Map.unmodifiable(_productPrices);

  Duration get trialRemaining {
    if (_snapshot.trialBlocked || _clockInvalid) return Duration.zero;
    final duration = trialEndsAt.difference(_effectiveNow);
    return duration.isNegative ? Duration.zero : duration;
  }

  bool get isTrial => !hasActiveSubscription && trialRemaining > Duration.zero;
  bool get hasActiveSubscription => _currentEntitlement != null;
  bool get canAccess => hasActiveSubscription || isTrial;
  bool get isLocked => !canAccess;
  SubscriptionPlan? get activePlan => _currentEntitlement?.plan;
  DateTime? get expiresAt => _currentEntitlement?.expiresAt;

  String get statusMessage {
    if (hasActiveSubscription) {
      return 'اشتراک شما فعال است؛ تمام امکانات در دسترس است.';
    }
    if (_clockInvalid) {
      return 'تاریخ و ساعت دستگاه را روی حالت خودکار قرار دهید و دوباره بررسی کنید.';
    }
    if (isTrial) return 'دسترسی رایگان ۳۰روزه از اولین اجرای فستینو فعال است.';
    return 'دسترسی رایگان ۳۰روزه تمام شده؛ برای ادامه اشتراک تهیه کنید.';
  }

  _Entitlement? get _currentEntitlement {
    _Entitlement? current;
    for (final receipt in _receipts.values) {
      final entitlement = _entitlement(receipt);
      if (entitlement == null ||
          !entitlement.expiresAt.isAfter(_effectiveNow)) {
        continue;
      }
      if (current == null || entitlement.expiresAt.isAfter(current.expiresAt)) {
        current = entitlement;
      }
    }
    return current;
  }

  _Entitlement? _entitlement(BazaarPurchase receipt) {
    final plan = _resolvePlan(receipt.productId);
    if (plan == null ||
        !receipt.verified ||
        receipt.purchaseState != 'PURCHASED' ||
        receipt.purchaseToken.trim().isEmpty ||
        receipt.isTrial != false) {
      // Unclassified market trials are not proof of a paid month/year.
      return null;
    }
    var expiry = _addCalendarMonths(receipt.purchaseTimeUtc, plan.months);
    if (receipt.expiresAtUtc != null &&
        receipt.expiresAtUtc!.isBefore(expiry)) {
      expiry = receipt.expiresAtUtc!.toUtc();
    }
    return _Entitlement(plan, expiry);
  }

  /// Called on app resume and at the access boundary by the global UI gate.
  /// A monotonic clock counts elapsed foreground time even if wall time moves
  /// backward. The persisted high-water mark protects subsequent launches.
  void refreshClock({bool persist = false}) {
    if (_disposed) return;
    final wasLocked = isLocked;
    final elapsed = _elapsed.elapsed;
    final monotonicNow = _effectiveNow.add(elapsed - _lastElapsed);
    _lastElapsed = elapsed;
    final wallNow = _now().toUtc();
    _effectiveNow = wallNow.isAfter(monotonicNow) ? wallNow : monotonicNow;
    _clockInvalid = wallNow.add(_clockTolerance).isBefore(_effectiveNow);
    _snapshot = _snapshot.copyWith(lastSeenUtc: _effectiveNow);
    if (persist ||
        _effectiveNow.difference(_lastPersistedUtc) >=
            const Duration(minutes: 1) ||
        (!wasLocked && isLocked)) {
      unawaited(_persist());
    }
    notifyListeners();
  }

  void clearError() {
    _error = null;
    _operationOutcome = null;
    if (!_disposed) notifyListeners();
  }

  Future<void> refreshBilling() async {
    if (_disposed || _busy || !configured) return;
    _beginOperation();
    try {
      final products = await _billing.loadProducts();
      _productPrices.clear();
      for (final product in products) {
        final plan = _resolvePlan(product.productId);
        if (plan != null && product.price.trim().isNotEmpty) {
          _productPrices[plan] = product.price;
        }
      }
      await _restore();
    } catch (error) {
      _recordError(error);
    } finally {
      _endOperation();
    }
  }

  Future<void> restorePurchases() async {
    if (_disposed || _busy) return;
    if (!configured) {
      _notConfigured();
      return;
    }
    _beginOperation();
    try {
      await _restore();
      _operationOutcome = hasActiveSubscription
          ? 'اشتراک فعال شما از بازار بازیابی شد.'
          : 'اشتراک پرداخت‌شده و فعالی برای این حساب بازار پیدا نشد.';
    } catch (error) {
      _recordError(error);
    } finally {
      _endOperation();
    }
  }

  Future<void> _restore() async {
    final restored = await _billing.restore();
    final verified = <BazaarPurchase>[];
    for (final receipt in restored) {
      if (await _billing.verifyCached(receipt) &&
          _entitlement(receipt) != null) {
        verified.add(receipt);
      }
    }
    // A successful inventory response is authoritative for revocation. When
    // Bazaar is unavailable the exception leaves our verified offline cache.
    final previous = Map<String, BazaarPurchase>.from(_receipts);
    for (final receipt in verified) {
      final existing = previous[receipt.purchaseToken];
      if (existing != null && existing.productId != receipt.productId) {
        throw const BillingException(
          'INCONSISTENT_PURCHASE',
          'اطلاعات خرید با پلن قبلی هماهنگ نیست؛ دوباره خریدها را بررسی کنید.',
        );
      }
    }
    final restoredTokens = verified
        .map((receipt) => receipt.purchaseToken)
        .toSet();
    _receipts.removeWhere((token, _) => !restoredTokens.contains(token));
    for (final receipt in verified) {
      _remember(receipt);
    }
    refreshClock();
    await _persist();
  }

  Future<void> buy(SubscriptionPlan plan) async {
    if (_disposed || _busy) return;
    if (!configured) {
      _notConfigured();
      return;
    }
    _beginOperation();
    try {
      final receipt = await _billing.purchase(plan);
      if (receipt == null) {
        _operationOutcome = 'خرید لغو شد؛ وضعیت اشتراک قبلی شما تغییری نکرد.';
        return;
      }
      if (_resolvePlan(receipt.productId) != plan ||
          !await _billing.verifyCached(receipt)) {
        throw const BillingException(
          'INVALID_PURCHASE',
          'تأیید خرید ممکن نشد؛ از گزینه بازیابی خرید استفاده کنید.',
        );
      }
      if (receipt.isTrial != false) {
        throw const BillingException(
          'TRIAL_PURCHASE',
          'این رسید دوره رایگان بازار است و اشتراک پرداخت‌شده را تأیید نمی‌کند.',
        );
      }
      if (_entitlement(receipt) == null) {
        throw const BillingException(
          'INVALID_PURCHASE',
          'این خرید، اشتراک فعال فستینو را تأیید نمی‌کند.',
        );
      }
      if (!_remember(receipt)) {
        throw const BillingException(
          'INCONSISTENT_PURCHASE',
          'اطلاعات خرید با پلن قبلی هماهنگ نیست؛ از بازیابی خرید استفاده کنید.',
        );
      }
      refreshClock();
      await _persist();
      _operationOutcome = hasActiveSubscription
          ? 'اشتراک شما فعال شد؛ با خیال راحت ادامه دهید.'
          : 'این رسید مربوط به دوره‌ای است که پایان یافته؛ خریدها را بازیابی کنید.';
    } catch (error) {
      _recordError(error);
    } finally {
      _endOperation();
    }
  }

  bool _remember(BazaarPurchase receipt) {
    if (_entitlement(receipt) == null) return false;
    final existing = _receipts[receipt.purchaseToken];
    if (existing != null) {
      if (existing.productId != receipt.productId) return false;
      // The same signed proof cannot restart access. A genuinely renewed
      // period may reuse a token, but needs a later signed purchase time and
      // distinct verified proof; older restore callbacks cannot roll it back.
      final renewed =
          receipt.purchaseTimeUtc.isAfter(existing.purchaseTimeUtc) &&
          receipt.originalJson != existing.originalJson &&
          receipt.dataSignature != existing.dataSignature;
      if (!renewed) return true;
    }
    _receipts[receipt.purchaseToken] = receipt;
    if (receipt.purchaseTimeUtc.isAfter(_effectiveNow)) {
      // Signed purchase time is a lower bound when the device clock is behind.
      _effectiveNow = receipt.purchaseTimeUtc.toUtc();
      _snapshot = _snapshot.copyWith(lastSeenUtc: _effectiveNow);
    }
    return true;
  }

  void _beginOperation() {
    _busy = true;
    _error = null;
    _operationOutcome = null;
    refreshClock();
  }

  void _endOperation() {
    _busy = false;
    if (!_disposed) notifyListeners();
  }

  void _notConfigured() {
    _error = 'خرید اشتراک پس از آماده‌سازی پرداخت بازار فعال می‌شود.';
    _operationOutcome = null;
    notifyListeners();
  }

  void _recordError(Object error) {
    _error = error is BillingException
        ? error.messageFa
        : 'ارتباط با بازار برقرار نشد؛ دوباره تلاش کنید.';
  }

  Future<void> _persist() {
    _lastPersistedUtc = _effectiveNow;
    final value = _snapshot.copyWith(
      receipts: _receipts.values.map((receipt) => receipt.toJson()).toList(),
    );
    _snapshot = value;
    final future = _pendingSave.then((_) => _store.save(value));
    _pendingSave = future.catchError((Object error) {
      _error = 'ذخیره وضعیت اشتراک ممکن نشد؛ فضای خالی دستگاه را بررسی کنید.';
      if (!_disposed) notifyListeners();
    });
    return _pendingSave;
  }

  /// Useful before leaving tests or explicitly resetting profile data.
  Future<void> flush() => _pendingSave;

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _elapsed.stop();
    unawaited(_billing.dispose());
    super.dispose();
  }
}

class _Entitlement {
  const _Entitlement(this.plan, this.expiresAt);
  final SubscriptionPlan plan;
  final DateTime expiresAt;
}

DateTime _addCalendarMonths(DateTime start, int months) {
  final utc = start.toUtc();
  final target = DateTime.utc(utc.year, utc.month + months);
  final lastDay = DateTime.utc(target.year, target.month + 1, 0).day;
  return DateTime.utc(
    target.year,
    target.month,
    utc.day > lastDay ? lastDay : utc.day,
    utc.hour,
    utc.minute,
    utc.second,
    utc.millisecond,
    utc.microsecond,
  );
}
