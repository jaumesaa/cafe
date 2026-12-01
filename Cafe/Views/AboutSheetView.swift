import AppKit
import SwiftUI

struct AboutSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    @State private var arrived = false

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [CafeTheme.glow.opacity(0.55), CafeTheme.glow.opacity(0.12), .clear],
                            center: .center,
                            startRadius: 4,
                            endRadius: 78
                        )
                    )
                    .frame(width: 156, height: 156)
                    .opacity(arrived ? 1 : 0)

                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 88, height: 88)
                    .shadow(color: .black.opacity(0.45), radius: 12, y: 7)
                    .scaleEffect(arrived ? 1 : 0.62)
                    .opacity(arrived ? 1 : 0)
            }
            .frame(height: 122)

            Text("Cafe")
                .font(.system(size: 26, weight: .bold, design: .rounded))
                .foregroundStyle(CafeTheme.ink)

            Text("Keep your Mac awake in style")
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundStyle(CafeTheme.inkMuted)
                .padding(.top, 3)

            Text("Version \(CafeInfo.version)")
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(CafeTheme.ink.opacity(0.72))
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Capsule().fill(.white.opacity(0.09)))
                .overlay(Capsule().strokeBorder(.white.opacity(0.10), lineWidth: 0.6))
                .padding(.top, 12)

            Text("Crafted for MacBooks by")
                .font(.system(size: 12, design: .rounded))
                .foregroundStyle(CafeTheme.inkMuted)
                .padding(.top, 22)

            GlassCapsuleButton(height: 38) {
                openURL(CafeInfo.website)
            } label: { hovering in
                HStack(spacing: 5) {
                    Text("mainlab.es/apps")
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 10, weight: .bold))
                        .offset(x: hovering ? 2.5 : 0, y: hovering ? -2.5 : 0)
                }
                .foregroundStyle(CafeTheme.amber)
            }
            .help("Open mainlab.es/apps")
            .padding(.top, 8)

            GlassCapsuleButton(tint: CafeTheme.amber.opacity(0.9), height: 38) {
                dismiss()
            } label: { _ in
                Text("Done")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
            }
            .keyboardShortcut(.defaultAction)
            .padding(.top, 10)
        }
        .padding(.horizontal, 26)
        .padding(.top, 14)
        .padding(.bottom, 24)
        .frame(width: 300)
        .background(AtmosphereBackground())
        .preferredColorScheme(.dark)
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.62).delay(0.08)) {
                arrived = true
            }
        }
    }
}
