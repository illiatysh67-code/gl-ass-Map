import SwiftUI

enum Theme {
    /// Light blue accent used across the UI.
    static let accent = Color(red: 0.55, green: 0.80, blue: 1.00)
}

/// Liquid Glass on iOS 26 / macOS 26+, frosted material on older systems.
struct GlassCard: ViewModifier {
    @AppStorage("liquidGlass") private var liquidGlass = true
    var radius: CGFloat = 22
    var tinted = false

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 26.0, macOS 26.0, *), liquidGlass {
            if tinted {
                content.glassEffect(.regular.tint(Theme.accent), in: .rect(cornerRadius: radius))
            } else {
                content.glassEffect(.regular, in: .rect(cornerRadius: radius))
            }
        } else {
            content
                .background(.ultraThinMaterial,
                            in: RoundedRectangle(cornerRadius: radius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .strokeBorder(tinted ? Theme.accent : Color.clear, lineWidth: 1)
                )
        }
    }
}

extension View {
    func glassCard(radius: CGFloat = 22, tinted: Bool = false) -> some View {
        modifier(GlassCard(radius: radius, tinted: tinted))
    }
}
