import SwiftUI

/// What every button in Cafe does under the pointer: it gives a little when pressed and
/// springs back. Hover is each button's own business (it differs by shape).
struct PressableStyle: ButtonStyle {
    var pressedScale: CGFloat = 0.94

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? pressedScale : 1)
            .brightness(configuration.isPressed ? -0.07 : 0)
            .animation(CafeMotion.press, value: configuration.isPressed)
    }
}

/// A round glass button with one symbol (the “i” in the corner).
struct GlassCircleButton: View {
    let symbol: String
    var size: CGFloat = 30
    let help: String
    let action: () -> Void

    @State private var hovering = false
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Image(systemName: symbol)
                .font(.system(size: size * 0.43, weight: .semibold, design: .rounded))
                .foregroundStyle(hovering ? CafeTheme.ink : CafeTheme.inkMuted)
                .symbolEffect(.bounce, value: taps)
                .frame(width: size, height: size)
                .contentShape(Circle())
                .glassEffect(.regular.interactive(), in: Circle())
        }
        .buttonStyle(PressableStyle(pressedScale: 0.86))
        .scaleEffect(hovering ? 1.09 : 1)
        .animation(CafeMotion.hover, value: hovering)
        .onHover { hovering = $0 }
        .help(help)
        .accessibilityLabel(help)
    }
}

/// The − and + beside a slider's value. Holding one keeps stepping.
struct StepButton: View {
    let symbol: String
    let label: String
    let enabled: Bool
    let action: () -> Void

    @State private var hovering = false
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 10, weight: .heavy))
                .foregroundStyle(hovering ? CafeTheme.ink : CafeTheme.ink.opacity(0.72))
                .symbolEffect(.bounce, value: taps)
                .frame(width: 24, height: 24)
                .background(Circle().fill(.white.opacity(hovering ? 0.20 : 0.085)))
                .overlay(Circle().strokeBorder(.white.opacity(hovering ? 0.26 : 0.10), lineWidth: 0.6))
                .contentShape(Circle())
        }
        .buttonStyle(PressableStyle(pressedScale: 0.82))
        .buttonRepeatBehavior(.enabled)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.28)
        .scaleEffect(hovering ? 1.08 : 1)
        .animation(CafeMotion.hover, value: hovering)
        .animation(CafeMotion.hover, value: enabled)
        .onHover { hovering = $0 && enabled }
        .onChange(of: enabled) {
            if !enabled { hovering = false }
        }
        .accessibilityLabel(label)
    }
}

/// A capsule of tinted glass that carries a whole-width action (Done, the website).
struct GlassCapsuleButton<Content: View>: View {
    var tint: Color? = nil
    var height: CGFloat = 36
    let action: () -> Void
    @ViewBuilder var label: (_ hovering: Bool) -> Content

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            label(hovering)
                .frame(maxWidth: .infinity)
                .frame(height: height)
                .contentShape(Capsule())
                .glassEffect(glass, in: Capsule())
        }
        .buttonStyle(PressableStyle(pressedScale: 0.96))
        .scaleEffect(hovering ? 1.02 : 1)
        .brightness(hovering ? 0.05 : 0)
        .animation(CafeMotion.hover, value: hovering)
        .onHover { hovering = $0 }
    }

    private var glass: Glass {
        if let tint {
            return .regular.tint(tint).interactive()
        }
        return .regular.interactive()
    }
}

/// “by mainlab.es/apps”: the link warms up and its arrow leans out on hover.
struct CreditsFooter: View {
    @Environment(\.openURL) private var openURL
    @State private var hovering = false

    var body: some View {
        Button {
            openURL(CafeInfo.website)
        } label: {
            HStack(spacing: 4) {
                Text("by")
                    .font(.system(size: 11, weight: .regular, design: .rounded))
                    .foregroundStyle(CafeTheme.inkMuted)
                Text("mainlab.es/apps")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(hovering ? CafeTheme.amber : CafeTheme.glow)
                Image(systemName: "arrow.up.right")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(CafeTheme.amber)
                    .opacity(hovering ? 1 : 0)
                    .offset(x: hovering ? 0 : -5, y: hovering ? 0 : 5)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Capsule().fill(.white.opacity(hovering ? 0.07 : 0)))
            .contentShape(Capsule())
        }
        .buttonStyle(PressableStyle(pressedScale: 0.95))
        .animation(CafeMotion.hover, value: hovering)
        .onHover { hovering = $0 }
        .help("Open mainlab.es/apps")
        .accessibilityLabel("mainlab.es apps website")
    }
}
