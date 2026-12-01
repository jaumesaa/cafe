import SwiftUI

/// The one big action: Keep Awake, and Stop once a session is running. A capsule of
/// tinted glass that lifts and glows under the pointer and sinks when pressed.
struct ActivateButton: View {
    var isActive: Bool
    var action: () -> Void

    /// False while another app is in front: the system then drains the tint from the
    /// glass, as it does for every prominent control.
    @Environment(\.appearsActive) private var appearsActive

    @State private var hovering = false
    @State private var nudges = 0

    private var tint: Color {
        isActive ? CafeTheme.stop : CafeTheme.amber
    }

    /// Espresso on amber, white on the stop red; light again once the amber is drained.
    private var darkLabel: Bool {
        !isActive && appearsActive
    }

    private var labelColor: Color {
        if darkLabel { return CafeTheme.espresso }
        return appearsActive ? .white : CafeTheme.ink.opacity(0.86)
    }

    private var glowOpacity: Double {
        guard appearsActive else { return 0.10 }
        return hovering ? 0.50 : 0.26
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                Image(systemName: isActive ? "stop.fill" : "cup.and.heat.waves.fill")
                    .font(.system(size: isActive ? 13 : 16, weight: .semibold))
                    .contentTransition(.symbolEffect(.replace))
                    .symbolEffect(.bounce, value: nudges)
                    .frame(width: 22)
                Text(isActive ? "Stop" : "Keep Awake")
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .tracking(0.2)
                    .contentTransition(.interpolate)
            }
            .foregroundStyle(labelColor)
            .shadow(color: darkLabel ? .white.opacity(0.30) : .black.opacity(0.28), radius: darkLabel ? 0.5 : 1.5, y: 1)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .contentShape(Capsule())
            .glassEffect(.regular.tint(tint.opacity(hovering ? 1 : 0.88)).interactive(), in: Capsule())
        }
        .buttonStyle(PressableStyle(pressedScale: 0.965))
        .scaleEffect(hovering ? 1.018 : 1)
        .shadow(color: tint.opacity(glowOpacity), radius: hovering ? 22 : 13, y: hovering ? 8 : 5)
        .animation(CafeMotion.hover, value: hovering)
        .animation(CafeMotion.scene, value: isActive)
        .animation(CafeMotion.hover, value: appearsActive)
        .onHover { inside in
            hovering = inside
            // The cup (or the stop square) hops once as the pointer arrives.
            if inside { nudges += 1 }
        }
        .accessibilityLabel(isActive ? "Stop keep awake" : "Keep Awake")
    }
}
