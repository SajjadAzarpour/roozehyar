/// The four full-access durations offered by Fastino.
enum SubscriptionPlan {
  monthly('monthly', 'شروع', 1, 149000, 'BAZAAR_MONTHLY_PRODUCT_ID'),
  quarterly('quarterly', 'ریتم', 3, 399000, 'BAZAAR_QUARTERLY_PRODUCT_ID'),
  halfYear('half_year', 'تعادل', 6, 699000, 'BAZAAR_HALF_YEAR_PRODUCT_ID'),
  yearly('yearly', 'همراه', 12, 1199000, 'BAZAAR_YEARLY_PRODUCT_ID');

  const SubscriptionPlan(
    this.id,
    this.titleFa,
    this.months,
    this.priceToman,
    this.configurationKey,
  );

  final String id;
  final String titleFa;
  final int months;
  final int priceToman;
  final String configurationKey;

  // Checkout already uses trimmed configuration. Resolve signed receipts
  // against that same canonical ID so accidental padding cannot prevent an
  // otherwise valid purchase from activating access.
  String get productId => (switch (this) {
    monthly => const String.fromEnvironment(
      'BAZAAR_MONTHLY_PRODUCT_ID',
      defaultValue: 'starter',
    ),
    quarterly => const String.fromEnvironment(
      'BAZAAR_QUARTERLY_PRODUCT_ID',
      defaultValue: 'ritm',
    ),
    halfYear => const String.fromEnvironment(
      'BAZAAR_HALF_YEAR_PRODUCT_ID',
      defaultValue: 'balance',
    ),
    yearly => const String.fromEnvironment(
      'BAZAAR_YEARLY_PRODUCT_ID',
      defaultValue: 'hamrah',
    ),
  }).trim();

  String get durationFa => switch (this) {
    monthly => '۱ ماهه',
    quarterly => '۳ ماهه',
    halfYear => '۶ ماهه',
    yearly => '۱۲ ماهه',
  };

  static SubscriptionPlan? fromProductId(String id) {
    if (id.isEmpty) return null;
    for (final plan in values) {
      if (plan.productId == id) return plan;
    }
    return null;
  }
}

abstract final class BazaarConfiguration {
  // Bazaar's public verification key belongs in the client; it contains no
  // private signing material. Explicit build overrides remain supported.
  static const defaultRsaPublicKey =
      'MIHNMA0GCSqGSIb3DQEBAQUAA4G7ADCBtwKBrwDCC/Yc5DrNt2/4K8eQCG5aadg8wXNrdNF6McfoN0Fl+eOA+OFXxr4Me65NrlM0TNtS7N6q+P8cjhHRBGn0DBRE6mEa/gE8vRigAdPUWhydxkJWPgkXbUo1NlFwzi8MPoedAOgyvt2zZStjFrccEVXstzj1M3AEpw/cBk9BJuPXJ2+5t8hI3VrHOC8jcDenEthcM3MLlCItZqGpvqpXfmrgorSZqGVfaEcTV5ONPc8CAwEAAQ==';
  static const rsaPublicKey = String.fromEnvironment(
    'BAZAAR_RSA_PUBLIC_KEY',
    defaultValue: defaultRsaPublicKey,
  );
  static bool get configured {
    final ids = SubscriptionPlan.values.map((p) => p.productId.trim()).toList();
    return rsaPublicKey.trim().isNotEmpty &&
        ids.every((id) => id.isNotEmpty) &&
        ids.toSet().length == ids.length;
  }
}
