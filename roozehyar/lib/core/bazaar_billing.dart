import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../domain/subscription/subscription_plan.dart';

class BazaarProduct {
  const BazaarProduct({
    required this.productId,
    required this.title,
    required this.description,
    required this.price,
  });
  final String productId;
  final String title;
  final String description;

  /// The formatted price returned by Bazaar; do not reinterpret its currency.
  final String price;

  factory BazaarProduct.fromJson(Map<String, dynamic> json) => BazaarProduct(
    productId: json['productId'] as String,
    title: json['title'] as String? ?? '',
    description: json['description'] as String? ?? '',
    price: json['price'] as String? ?? '',
  );
}

class BazaarTrialInfo {
  const BazaarTrialInfo({required this.isAvailable, required this.periodDays});
  final bool isAvailable;
  final int periodDays;
}

class BazaarPurchase {
  const BazaarPurchase({
    required this.productId,
    required this.purchaseTimeUtc,
    required this.purchaseToken,
    required this.originalJson,
    required this.dataSignature,
    required this.verified,
    this.orderId = '',
    this.purchaseState = 'PURCHASED',
    this.isTrial,
    this.expiresAtUtc,
  });

  final String productId;
  final DateTime purchaseTimeUtc;
  final String purchaseToken;
  final String originalJson;
  final String dataSignature;

  /// Only true after native RSA verification. Cached values are reverified.
  final bool verified;
  final String orderId;
  final String purchaseState;

  /// Null means the receipt does not establish whether this is a paid period.
  final bool? isTrial;

  /// Poolakey 2.2.0 does not return expiry. Reserved for a verified authority.
  final DateTime? expiresAtUtc;

  factory BazaarPurchase.fromJson(Map<String, dynamic> json) {
    final time = json['purchaseTime'];
    return BazaarPurchase(
      productId: json['productId'] as String,
      purchaseTimeUtc: time is num
          ? DateTime.fromMillisecondsSinceEpoch(time.toInt(), isUtc: true)
          : DateTime.parse(json['purchaseTimeUtc'] as String).toUtc(),
      purchaseToken: json['purchaseToken'] as String,
      originalJson: json['originalJson'] as String,
      dataSignature: json['dataSignature'] as String,
      verified: json['verified'] == true,
      orderId: json['orderId'] as String? ?? '',
      purchaseState: json['purchaseState'] as String? ?? 'PURCHASED',
      isTrial: json['isTrial'] as bool?,
      expiresAtUtc: json['expiresAtUtc'] is String
          ? DateTime.parse(json['expiresAtUtc'] as String).toUtc()
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'productId': productId,
    'purchaseTime': purchaseTimeUtc.millisecondsSinceEpoch,
    'purchaseToken': purchaseToken,
    'originalJson': originalJson,
    'dataSignature': dataSignature,
    'verified': verified,
    'orderId': orderId,
    'purchaseState': purchaseState,
    'isTrial': isTrial,
    if (expiresAtUtc != null) 'expiresAtUtc': expiresAtUtc!.toIso8601String(),
  };
}

class BillingException implements Exception {
  const BillingException(this.code, this.messageFa);
  final String code;
  final String messageFa;
  @override
  String toString() => messageFa;
}

/// Injectable purchase boundary. Application tests can supply a fake gateway.
abstract class BazaarBilling {
  bool get configured;
  Future<List<BazaarProduct>> loadProducts();
  Future<List<BazaarPurchase>> restore();

  /// Cancellation returns null and must preserve the current entitlement.
  Future<BazaarPurchase?> purchase(SubscriptionPlan plan);
  Future<bool> verifyCached(BazaarPurchase receipt);
  Future<BazaarTrialInfo> checkTrial();
  Future<void> dispose();
}

class PlatformBazaarBilling implements BazaarBilling {
  PlatformBazaarBilling({
    MethodChannel? channel,
    String rsaPublicKey = BazaarConfiguration.rsaPublicKey,
    Map<SubscriptionPlan, String>? productIds,
  }) : _channel = channel ?? const MethodChannel('ir.roozehyar/bazaar_billing'),
       _rsaPublicKey = rsaPublicKey.trim(),
       _productIds = Map.unmodifiable(
         productIds ??
             {for (final p in SubscriptionPlan.values) p: p.productId},
       );

  final MethodChannel _channel;
  final String _rsaPublicKey;
  final Map<SubscriptionPlan, String> _productIds;
  Future<void>? _connection;

  @override
  bool get configured {
    final ids = SubscriptionPlan.values
        .map((plan) => _productIds[plan]?.trim() ?? '')
        .toList();
    return _rsaPublicKey.isNotEmpty &&
        ids.every((id) => id.isNotEmpty) &&
        ids.toSet().length == ids.length;
  }

  List<String> get _ids => [
    for (final plan in SubscriptionPlan.values) _productIds[plan]!.trim(),
  ];

  bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<void> _connect() {
    if (!configured) {
      throw const BillingException(
        'NOT_CONFIGURED',
        'خرید اشتراک پس از آماده‌سازی پرداخت بازار فعال می‌شود.',
      );
    }
    if (!_supported) {
      throw const BillingException(
        'UNSUPPORTED',
        'خرید اشتراک از طریق کافه‌بازار در نسخه اندروید در دسترس است.',
      );
    }
    return _connection ??=
        _call<void>('configure', {
          'rsaPublicKey': _rsaPublicKey,
          'productIds': _ids,
        }).then((_) {}).catchError((Object error) {
          _connection = null;
          throw error;
        });
  }

  Future<T?> _call<T>(String method, [Object? arguments]) async {
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } on MissingPluginException {
      _connection = null;
      throw const BillingException(
        'UNAVAILABLE',
        'پرداخت بازار روی این دستگاه در دسترس نیست.',
      );
    } on PlatformException catch (error) {
      if (const {
        'DISCONNECTED',
        'BAZAAR_UNAVAILABLE',
        'UNAVAILABLE',
        'TIMEOUT',
      }.contains(error.code)) {
        _connection = null;
      }
      // Android returns fixed, safe UI messages, never raw exception details.
      throw BillingException(
        error.code,
        error.message ?? 'ارتباط با بازار برقرار نشد؛ دوباره تلاش کنید.',
      );
    }
  }

  @override
  Future<List<BazaarProduct>> loadProducts() async {
    await _connect();
    final raw = await _call<List<dynamic>>('loadProducts');
    return (raw ?? const [])
        .map((row) => BazaarProduct.fromJson(Map<String, dynamic>.from(row)))
        .toList(growable: false);
  }

  @override
  Future<List<BazaarPurchase>> restore() async {
    await _connect();
    final raw = await _call<List<dynamic>>('restore');
    return (raw ?? const [])
        .map((row) => BazaarPurchase.fromJson(Map<String, dynamic>.from(row)))
        .toList(growable: false);
  }

  @override
  Future<BazaarPurchase?> purchase(SubscriptionPlan plan) async {
    await _connect();
    final raw = await _call<Map<dynamic, dynamic>>('purchase', {
      'productId': _productIds[plan]!.trim(),
    });
    return raw == null
        ? null
        : BazaarPurchase.fromJson(Map<String, dynamic>.from(raw));
  }

  @override
  Future<bool> verifyCached(BazaarPurchase receipt) async {
    if (!configured || !_supported) return false;
    try {
      // This verifies locally and does not require Bazaar or an internet link.
      return await _call<bool>('verifyCached', {
            'rsaPublicKey': _rsaPublicKey,
            'productIds': _ids,
            'receipt': receipt.toJson(),
          }) ==
          true;
    } on BillingException {
      return false;
    } on FormatException {
      return false;
    }
  }

  @override
  Future<BazaarTrialInfo> checkTrial() async {
    await _connect();
    final raw = await _call<Map<dynamic, dynamic>>('checkTrial');
    return BazaarTrialInfo(
      isAvailable: raw?['isAvailable'] == true,
      periodDays: (raw?['periodDays'] as num?)?.toInt() ?? 0,
    );
  }

  @override
  Future<void> dispose() async {
    _connection = null;
    if (!_supported) return;
    try {
      await _call<void>('disconnect');
    } on BillingException {
      // Activity teardown also disconnects the native billing service.
    }
  }
}
