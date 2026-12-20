import Foundation

#if os(iOS)
import UIKit
typealias PlatformImage = UIImage
typealias PlatformColor = UIColor
#else
import AppKit
typealias PlatformImage = NSImage
typealias PlatformColor = NSColor
#endif

/// The user's location marker. Uses the glass arrow from the asset catalog,
/// falling back to an SF Symbol if the asset is missing.
enum MarkerRenderer {
    static func arrowImage() -> PlatformImage? {
        if let image = PlatformImage(named: "NavArrow") {
            return image
        }
        #if os(iOS)
        let accent = UIColor(red: 0.55, green: 0.80, blue: 1.0, alpha: 1)
        let config = UIImage.SymbolConfiguration(pointSize: 34, weight: .bold)
            .applying(UIImage.SymbolConfiguration(paletteColors: [.white, accent]))
        return UIImage(systemName: "location.north.fill", withConfiguration: config)
        #else
        let accent = NSColor(red: 0.55, green: 0.80, blue: 1.0, alpha: 1)
        let config = NSImage.SymbolConfiguration(pointSize: 34, weight: .bold)
            .applying(NSImage.SymbolConfiguration(paletteColors: [.white, accent]))
        return NSImage(systemSymbolName: "location.north.fill", accessibilityDescription: nil)?
            .withSymbolConfiguration(config)
        #endif
    }
}
