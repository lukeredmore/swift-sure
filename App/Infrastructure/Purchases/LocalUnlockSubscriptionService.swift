#if SURE_LOCAL_UNLOCK
import Foundation

/// Always-unlocked subscription service for self-hosted personal fork builds.
@MainActor
final class LocalUnlockSubscriptionService: SubscriptionServicing {
  func plans() async throws -> [SubscriptionPlan] { [] }

  func entitlement() async -> SubscriptionEntitlement? {
    SubscriptionEntitlement(expiration: .distantFuture, renewalCancelled: false)
  }

  func purchase(_ id: String) async throws -> SubscriptionPurchaseOutcome { .completed }

  func restore() async throws {}

  func observe(_ changed: @escaping @MainActor () async -> Void) async {}
}
#endif
