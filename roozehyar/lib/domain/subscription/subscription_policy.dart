/// One introductory period from the persisted first launch, including time
/// outside the app. Updating its length never creates a new launch anchor.
abstract final class SubscriptionPolicy {
  static const freeTrialDuration = Duration(days: 30);
}
