import AppKit
import SwiftUI

// MARK: - Readouts

/// The chosen duration, big: “1h 30m”, or ∞ when nothing is set.
struct DurationReadout: View {
    let hours: Int
    let minutes: Int

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            if hours == 0 && minutes == 0 {
                Image(systemName: "infinity")
                    .font(.system(size: 46, weight: .light, design: .rounded))
                    .foregroundStyle(CafeTheme.ink)
                    .transition(.blurReplace)
            } else {
                if hours > 0 {
                    number(hours)
                    unit("h")
                        .padding(.trailing, minutes > 0 ? 9 : 0)
                }
                if minutes > 0 {
                    number(minutes)
                    unit("m")
                }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 58)
        .animation(.snappy(duration: 0.28), value: hours)
        .animation(.snappy(duration: 0.28), value: minutes)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private func number(_ value: Int) -> some View {
        Text("\(value)")
            .font(.system(size: 50, weight: .light, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(CafeTheme.ink)
            .contentTransition(.numericText(value: Double(value)))
            .transition(.blurReplace)
    }

    private func unit(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 24, weight: .regular, design: .rounded))
            .foregroundStyle(CafeTheme.inkMuted)
            .transition(.blurReplace)
    }

    private var accessibilityText: String {
        if hours == 0 && minutes == 0 { return "Duration: unlimited" }
        return "Duration: \(hours) hours \(minutes) minutes"
    }
}

/// The running countdown.
struct CountdownReadout: View {
    let text: String

    var body: some View {
        Group {
            if text == "∞" {
                Image(systemName: "infinity")
                    .font(.system(size: 50, weight: .light, design: .rounded))
            } else {
                Text(text)
                    .font(.system(size: 54, weight: .light, design: .rounded))
                    .monospacedDigit()
                    .tracking(1.2)
                    .contentTransition(.numericText(countsDown: true))
            }
        }
        .foregroundStyle(CafeTheme.ink)
        .frame(maxWidth: .infinity)
        .frame(height: 60)
        .animation(.snappy(duration: 0.25), value: text)
        .accessibilityLabel("Remaining \(text)")
    }
}

// MARK: - Presets

/// One-tap durations, as a glass segmented control whose selection slides between them.
struct PresetBar: View {
    @EnvironmentObject private var appState: AppState
    @Namespace private var selection

    private struct Preset: Identifiable {
        let minutes: Int
        var id: Int { minutes }
        var title: String {
            minutes >= 60 ? "\(minutes / 60)h" : "\(minutes)m"
        }
    }

    private let presets = [15, 30, 60, 120, 240, 0].map(Preset.init)

    private var selectedMinutes: Int {
        appState.hours * 60 + appState.minutes
    }

    var body: some View {
        HStack(spacing: 2) {
            ForEach(presets) { preset in
                PresetChip(
                    title: preset.minutes == 0 ? nil : preset.title,
                    isSelected: preset.minutes == selectedMinutes,
                    namespace: selection
                ) {
                    guard preset.minutes != selectedMinutes else { return }
                    Haptics.choice()
                    withAnimation(CafeMotion.morph) {
                        appState.hours = preset.minutes / 60
                        appState.minutes = preset.minutes % 60
                    }
                }
                .accessibilityLabel(preset.minutes == 0 ? "Unlimited" : preset.title)
            }
        }
        .padding(4)
        .glassEffect(.regular, in: Capsule())
        .animation(CafeMotion.morph, value: selectedMinutes)
    }
}

private struct PresetChip: View {
    /// nil is the ∞ chip.
    let title: String?
    let isSelected: Bool
    let namespace: Namespace.ID
    let action: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Group {
                if let title {
                    Text(title)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                } else {
                    Image(systemName: "infinity")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                }
            }
            .foregroundStyle(isSelected ? CafeTheme.espresso : (hovering ? CafeTheme.ink : CafeTheme.ink.opacity(0.66)))
            .frame(maxWidth: .infinity)
            .frame(height: 30)
            .background {
                if isSelected {
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [CafeTheme.foam, CafeTheme.crema],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .overlay(Capsule().strokeBorder(.white.opacity(0.55), lineWidth: 0.7))
                        .shadow(color: CafeTheme.amber.opacity(0.35), radius: 7, y: 1)
                        .matchedGeometryEffect(id: "selection", in: namespace)
                } else if hovering {
                    Capsule()
                        .fill(.white.opacity(0.10))
                        .transition(.opacity)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(PressableStyle(pressedScale: 0.90))
        .animation(CafeMotion.hover, value: hovering)
        .onHover { hovering = $0 }
    }
}

// MARK: - Sliders

/// Hours and minutes, on one pane of glass.
struct DurationPanel: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        VStack(spacing: 12) {
            GlassTimeSlider(title: "Hours", value: $appState.hours, range: 0...12, tickEvery: 1)
            GlassTimeSlider(title: "Minutes", value: $appState.minutes, range: 0...59, tickEvery: 15)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
    }
}

/// A slider in the manner of the system's glass ones: a white thumb that turns into a
/// larger drop of clear glass while it is held. Click anywhere on the track to jump;
/// the trackpad ticks on every step; − and + step precisely.
///
/// The mouse is followed by an AppKit view laid over the track (`TrackInput`), not by a
/// SwiftUI gesture: it takes the very first click even when Cafe is not the front app,
/// and a press on it can never be taken for dragging the window.
struct GlassTimeSlider: View {
    let title: String
    @Binding var value: Int
    let range: ClosedRange<Int>
    /// A dot under the track every this many steps.
    let tickEvery: Int

    @State private var isDragging = false
    @State private var hovering = false

    private let restWidth: CGFloat = 26
    private let trackHeight: CGFloat = 6

    var body: some View {
        VStack(spacing: 5) {
            HStack(spacing: 7) {
                Text(title.uppercased())
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .tracking(1.3)
                    .foregroundStyle(CafeTheme.inkMuted)
                Spacer()
                StepButton(symbol: "minus", label: "Fewer \(title.lowercased())", enabled: value > range.lowerBound) {
                    step(-1)
                }
                Text("\(value)")
                    .font(.system(size: 19, weight: .medium, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(CafeTheme.ink)
                    .contentTransition(.numericText(value: Double(value)))
                    .frame(minWidth: 28)
                    .animation(.snappy(duration: 0.22), value: value)
                StepButton(symbol: "plus", label: "More \(title.lowercased())", enabled: value < range.upperBound) {
                    step(1)
                }
            }
            track
        }
    }

    private func step(_ delta: Int) {
        let next = min(max(range.lowerBound, value + delta), range.upperBound)
        guard next != value else { return }
        value = next
        Haptics.tick()
    }

    private var thumbSize: CGSize {
        if isDragging { return CGSize(width: 38, height: 24) }
        if hovering { return CGSize(width: 29, height: 19) }
        return CGSize(width: restWidth, height: 17)
    }

    private var span: Int {
        max(1, range.upperBound - range.lowerBound)
    }

    private var track: some View {
        GeometryReader { geo in
            let usable = max(1, geo.size.width - restWidth)
            let progress = CGFloat(value - range.lowerBound) / CGFloat(span)
            let centerX = restWidth / 2 + progress * usable
            let thumb = thumbSize

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(.white.opacity(hovering || isDragging ? 0.16 : 0.11))
                    .frame(height: trackHeight)

                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [CafeTheme.coffeeHighlight, CafeTheme.amber],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: max(trackHeight, centerX), height: trackHeight)
                    .shadow(color: CafeTheme.amber.opacity(isDragging ? 0.60 : 0.28), radius: isDragging ? 9 : 4)

                ForEach(Array(stride(from: range.lowerBound, through: range.upperBound, by: tickEvery)), id: \.self) { tick in
                    let x = restWidth / 2 + CGFloat(tick - range.lowerBound) / CGFloat(span) * usable
                    Circle()
                        .fill(tick <= value ? CafeTheme.amber.opacity(0.55) : .white.opacity(0.16))
                        .frame(width: 2.5, height: 2.5)
                        .offset(x: x - 1.25, y: 9.5)
                }

                Capsule()
                    .fill(.white.opacity(isDragging ? 0.16 : 0.97))
                    .overlay(Capsule().strokeBorder(.white.opacity(isDragging ? 0.55 : 0), lineWidth: 0.8))
                    .glassEffect(isDragging ? .clear : .identity, in: Capsule())
                    .shadow(color: .black.opacity(isDragging ? 0.30 : 0.38), radius: isDragging ? 9 : 3.5, y: isDragging ? 3 : 1.5)
                    .frame(width: thumb.width, height: thumb.height)
                    .offset(x: centerX - thumb.width / 2)
            }
            .frame(height: geo.size.height)
            .overlay {
                TrackInput(
                    onPress: { x in
                        if !isDragging { isDragging = true }
                        let p = min(max(0, (x - restWidth / 2) / usable), 1)
                        let stepped = range.lowerBound + Int((Double(p) * Double(span)).rounded())
                        if stepped != value {
                            value = stepped
                            Haptics.tick()
                        }
                    },
                    onRelease: { isDragging = false },
                    onHover: { hovering = $0 }
                )
            }
            .animation(.interactiveSpring(response: 0.24, dampingFraction: 0.80), value: value)
            .animation(CafeMotion.morph, value: isDragging)
            .animation(CafeMotion.hover, value: hovering)
        }
        .frame(height: 26)
        .accessibilityElement()
        .accessibilityLabel(title)
        .accessibilityValue("\(value)")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: step(1)
            case .decrement: step(-1)
            @unknown default: break
            }
        }
        #if DEBUG || CAFE_TESTHOOKS
        .onAppear {
            // Lets a snapshot show the held state of one slider.
            if ProcessInfo.processInfo.environment["CAFE_HOLD_SLIDER"] == title {
                isDragging = true
            }
        }
        #endif
    }
}

/// The slider's hands. Reports where on the track the pointer is pressed (on the press
/// and on every move while held), when it lets go, and when the pointer is over it.
private struct TrackInput: NSViewRepresentable {
    var onPress: (CGFloat) -> Void
    var onRelease: () -> Void
    var onHover: (Bool) -> Void

    func makeNSView(context: Context) -> TrackInputView {
        let view = TrackInputView()
        configure(view)
        return view
    }

    func updateNSView(_ view: TrackInputView, context: Context) {
        configure(view)
    }

    private func configure(_ view: TrackInputView) {
        view.onPress = onPress
        view.onRelease = onRelease
        view.onHover = onHover
    }
}

private final class TrackInputView: NSView {
    var onPress: ((CGFloat) -> Void)?
    var onRelease: (() -> Void)?
    var onHover: ((Bool) -> Void)?

    private var hoverArea: NSTrackingArea?

    override var isFlipped: Bool { true }

    /// A press here adjusts the slider; it never drags the window.
    override var mouseDownCanMoveWindow: Bool { false }

    /// The first click on a window that is not in front already moves the slider.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    /// VoiceOver uses the SwiftUI element around the track, not this view.
    override func isAccessibilityElement() -> Bool { false }

    override func mouseDown(with event: NSEvent) {
        onPress?(convert(event.locationInWindow, from: nil).x)
    }

    override func mouseDragged(with event: NSEvent) {
        onPress?(convert(event.locationInWindow, from: nil).x)
    }

    override func mouseUp(with event: NSEvent) {
        onRelease?()
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let hoverArea {
            removeTrackingArea(hoverArea)
        }
        let area = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self)
        addTrackingArea(area)
        hoverArea = area
    }

    override func mouseEntered(with event: NSEvent) {
        onHover?(true)
    }

    override func mouseExited(with event: NSEvent) {
        onHover?(false)
    }
}
