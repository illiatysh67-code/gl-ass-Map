import SwiftUI

/// Liquid Glass on iOS 26 / macOS 26+, frosted material on older systems.
struct GlassCard: ViewModifier {
    @AppStorage("liquidGlass") private var liquidGlass = true
    var radius: CGFloat = 22

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 26.0, macOS 26.0, *), liquidGlass {
            content.glassEffect(.regular, in: .rect(cornerRadius: radius))
        } else {
            content.background(.ultraThinMaterial,
                               in: RoundedRectangle(cornerRadius: radius, style: .continuous))
        }
    }
}

extension View {
    func glassCard(radius: CGFloat = 22) -> some View {
        modifier(GlassCard(radius: radius))
    }
}
