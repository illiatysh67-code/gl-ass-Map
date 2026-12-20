#if os(iOS)
import ActivityKit
import Foundation

/// Starts, updates and ends the navigation Live Activity (Dynamic Island / Lock Screen).
final class NavigationLiveActivity {
    private var activity: Activity<NavigationAttributes>?

    func start(destination: String, state: NavigationState) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let attributes = NavigationAttributes(destination: destination)
        let content = ActivityContent(state: contentState(state), staleDate: nil)
        activity = try? Activity.request(attributes: attributes, content: content, pushType: nil)
    }

    func update(_ state: NavigationState) {
        guard let activity else { return }
        let content = ActivityContent(state: contentState(state), staleDate: nil)
        Task { await activity.update(content) }
    }

    func end() {
        guard let current = activity else { return }
        activity = nil
        Task { await current.end(nil, dismissalPolicy: .immediate) }
    }

    private func contentState(_ state: NavigationState) -> NavigationAttributes.ContentState {
        NavigationAttributes.ContentState(
            instruction: state.currentInstruction,
            nextInstruction: state.nextInstruction,
            remainingKm: state.remainingKm,
            minutesLeft: state.minutesLeft,
            arrival: state.arrival)
    }
}
#endif
