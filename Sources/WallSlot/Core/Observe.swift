import Foundation
import Observation

/// Runs `body` now and again on the main actor whenever an `@Observable` value it read changes.
/// Keep the returned token alive; dropping it stops the observation.
@MainActor
final class ObservationToken {
    private var active = true
    func cancel() { active = false }
    fileprivate var isActive: Bool { active }
}

@MainActor @discardableResult
func observeChanges(_ body: @escaping @MainActor () -> Void) -> ObservationToken {
    let token = ObservationToken()
    track(body, token: token)
    return token
}

@MainActor
private func track(_ body: @escaping @MainActor () -> Void, token: ObservationToken) {
    guard token.isActive else { return }
    withObservationTracking {
        body()
    } onChange: { [weak token] in
        Task { @MainActor in
            guard let token else { return }
            track(body, token: token)
        }
    }
}
