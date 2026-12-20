import SwiftUI

#if os(iOS)
import UIKit
typealias PlatformImage = UIImage
#else
import AppKit
typealias PlatformImage = NSImage
#endif

/// Glass-styled light blue arrow used as the user's location marker.
struct ArrowMarker: View {
    var body: some View {
        ZStack {
            Circle()
                .fill(.ultraThinMaterial)
                .overlay(Circle().fill(Theme.accent.opacity(0.35)))
                .frame(width: 56, height: 56)
            Image(systemName: "location.north.fill")
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(
                    LinearGradient(colors: [.white, Theme.accent],
                                   startPoint: .top, endPoint: .bottom)
                )
                .shadow(color: Theme.accent.opacity(0.9), radius: 6)
        }
        .frame(width: 56, height: 56)
    }
}

enum MarkerRenderer {
    static func arrowImage() -> PlatformImage? {
        let renderer = ImageRenderer(content: ArrowMarker())
        renderer.scale = 2
        #if os(iOS)
        return renderer.uiImage
        #else
        return renderer.nsImage
        #endif
    }
}
