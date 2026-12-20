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
    var interactive = false

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 26.0, macOS 26.0, *), liquidGlass {
            content.glassEffect(makeGlass(), in: .rect(cornerRadius: radius))
        } else {
            content
                .background(.ultraThinMaterial,
                            in: RoundedRectangle(cornerRadius: radius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .strokeBorder(tinted ? Theme.accent : Color.white.opacity(0.12), lineWidth: 1)
                )
        }
    }

    @available(iOS 26.0, macOS 26.0, *)
    private func makeGlass() -> Glass {
        var glass: Glass = .regular
        if tinted { glass = glass.tint(Theme.accent) }
        if interactive { glass = glass.interactive() }
        return glass
    }
}

extension View {
    func glassCard(radius: CGFloat = 22, tinted: Bool = false, interactive: Bool = false) -> some View {
        modifier(GlassCard(radius: radius, tinted: tinted, interactive: interactive))
    }
}

/// Groups nearby glass elements so they blend like iOS 26 controls.
struct GlassGroup<Content: View>: View {
    var spacing: CGFloat = 12
    @ViewBuilder var content: () -> Content

    @ViewBuilder
    var body: some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) {
                content()
            }
        } else {
            content()
        }
    }
}

extension View {
    /// Shows a sheet over a blurred, frosted version of the map.
    @ViewBuilder
    func glassSheet() -> some View {
        #if os(iOS)
        if #available(iOS 16.4, *) {
            self
                .presentationBackground(.ultraThinMaterial)
                .presentationDetents([.medium, .large])
        } else {
            self
        }
        #else
        self
        #endif
    }
}
