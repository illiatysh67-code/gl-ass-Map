import Foundation
#if os(iOS)
import ActivityKit

/// Shared by the app and the widget extension for the Dynamic Island / Lock Screen.
struct NavigationAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var instruction: String
        var nextInstruction: String?
        var remainingKm: Double
        var minutesLeft: Int
        var arrival: Date
    }

    var destination: String
}
#endif
