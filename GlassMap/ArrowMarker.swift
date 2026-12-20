import Foundation

#if os(iOS)
import UIKit
typealias PlatformImage = UIImage
#else
import AppKit
typealias PlatformImage = NSImage
#endif

/// Light blue location arrow for the user's position.
/// Built from an SF Symbol with a palette, so it needs no SwiftUI renderer
/// (ImageRenderer is main-actor isolated and failed in the nonisolated map code).
enum MarkerRenderer {
    static func arrowImage() -> PlatformImage? {
        #if os(iOS)
        let accent = UIColor(red: 0.55, green: 0.80, blue: 1.0, alpha: 1)
        let config = UIImage.SymbolConfiguration(pointSize: 30, weight: .bold)
            .applying(UIImage.SymbolConfiguration(paletteColors: [.white, accent]))
        return UIImage(systemName: "location.north.fill", withConfiguration: config)
        #else
        let accent = NSColor(red: 0.55, green: 0.80, blue: 1.0, alpha: 1)
        let config = NSImage.SymbolConfiguration(pointSize: 30, weight: .bold)
            .applying(NSImage.SymbolConfiguration(paletteColors: [.white, accent]))
        return NSImage(systemSymbolName: "location.north.fill", accessibilityDescription: nil)?
            .withSymbolConfiguration(config)
        #endif
    }
}
