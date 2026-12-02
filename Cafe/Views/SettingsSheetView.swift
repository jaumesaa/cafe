import AppKit
import SwiftUI

/// Cafe's settings: for now, how the cup in the menu bar is drawn.
struct SettingsSheetView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Settings")
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundStyle(CafeTheme.ink)
                .frame(maxWidth: .infinity)

            Text("MENU BAR ICON")
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .tracking(1.3)
                .foregroundStyle(CafeTheme.inkMuted)
                .padding(.top, 22)

            HStack(spacing: 10) {
                ForEach(MenuBarIconStyle.allCases, id: \.self) { style in
                    IconStyleCard(style: style, isSelected: appState.menuBarIconStyle == style) {
                        guard appState.menuBarIconStyle != style else { return }
                        Haptics.choice()
                        withAnimation(CafeMotion.morph) {
                            appState.menuBarIconStyle = style
                        }
                    }
                }
            }
            .padding(.top, 9)

            Text("The cup sits in the menu bar while Cafe keeps your Mac awake, and empties as the time runs out.")
                .font(.system(size: 12, design: .rounded))
                .foregroundStyle(CafeTheme.inkMuted)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 12)

            GlassCapsuleButton(tint: CafeTheme.amber.opacity(0.9), height: 38) {
                dismiss()
            } label: { _ in
                Text("Done")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
            }
            .keyboardShortcut(.defaultAction)
            .padding(.top, 20)
        }
        .padding(.horizontal, 24)
        .padding(.top, 22)
        .padding(.bottom, 22)
        .frame(width: 330)
        .background(AtmosphereBackground())
        .preferredColorScheme(.dark)
    }
}

/// One way of drawing the cup, shown as it will look among the other menu-bar icons.
private struct IconStyleCard: View {
    let style: MenuBarIconStyle
    let isSelected: Bool
    let action: () -> Void

    @State private var hovering = false

    private static let renderer = CupStatusIconRenderer()

    private var title: String {
        style == .monochrome ? "Monochrome" : "Color"
    }

    private var caption: String {
        style == .monochrome ? "Like the other icons" : "In coffee colors"
    }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 10) {
                // A piece of menu bar: the cup between two neighbours.
                HStack(spacing: 11) {
                    Image(systemName: "wifi")
                    cup
                    Image(systemName: "battery.75percent")
                }
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.white.opacity(0.92))
                .frame(maxWidth: .infinity)
                .frame(height: 34)
                .background(Capsule().fill(.black.opacity(0.32)))
                .overlay(Capsule().strokeBorder(.white.opacity(0.08), lineWidth: 0.6))

                VStack(spacing: 2) {
                    HStack(spacing: 5) {
                        if isSelected {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(CafeTheme.espresso, CafeTheme.amber)
                                .transition(.scale(scale: 0.4).combined(with: .opacity))
                        }
                        Text(title)
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(CafeTheme.ink)
                    }
                    Text(caption)
                        .font(.system(size: 10.5, design: .rounded))
                        .foregroundStyle(CafeTheme.inkMuted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
            }
            .padding(.horizontal, 10)
            .padding(.top, 10)
            .padding(.bottom, 11)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(.white.opacity(isSelected ? 0.12 : (hovering ? 0.09 : 0.05)))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(isSelected ? CafeTheme.amber : .white.opacity(hovering ? 0.22 : 0.10), lineWidth: isSelected ? 1.6 : 0.8)
            )
            .shadow(color: CafeTheme.amber.opacity(isSelected ? 0.28 : 0), radius: 10)
            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(PressableStyle(pressedScale: 0.96))
        .animation(CafeMotion.hover, value: hovering)
        .onHover { hovering = $0 }
        .accessibilityLabel("\(title) menu bar icon")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var cup: some View {
        Image(nsImage: Self.renderer.image(size: NSSize(width: 22, height: 22), fillLevel: 0.7, style: style))
            .renderingMode(style == .monochrome ? .template : .original)
            .frame(width: 22, height: 22)
    }
}
