import AppKit
import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.openWindow) private var openWindow

    @State private var showAbout = false
    @State private var showSettings = false

    var body: some View {
        ZStack(alignment: .topTrailing) {
            AtmosphereBackground(active: appState.isActive)

            Group {
                if appState.isActive {
                    ActiveSessionView()
                        .transition(.blurReplace.combined(with: .scale(0.97)))
                } else {
                    SetupSessionView()
                        .transition(.blurReplace.combined(with: .scale(0.97)))
                }
            }
            .ignoresSafeArea(.container, edges: .top)

            HStack(spacing: 8) {
                GlassCircleButton(symbol: "gearshape", help: "Settings") {
                    showSettings = true
                }
                GlassCircleButton(symbol: "info", help: "About Cafe") {
                    showAbout = true
                }
            }
            .padding(.top, 9)
            .padding(.trailing, 12)
            .ignoresSafeArea(.container, edges: .top)
        }
        .frame(
            width: CafeMetrics.windowSize.width,
            height: CafeMetrics.windowSize.height - CafeMetrics.titleBarHeight
        )
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showAbout) {
            AboutSheetView()
        }
        .sheet(isPresented: $showSettings) {
            SettingsSheetView()
                .environmentObject(appState)
        }
        .animation(CafeMotion.scene, value: appState.isActive)
        .transaction { transaction in
            // Nothing animates in a window nobody can see. An animation started while
            // the window is ordered out (the steam stopping at 75%, a countdown change)
            // never gets a frame to finish on, and keeps re-rendering the cup.
            if !isOnScreen {
                transaction.animation = nil
                transaction.disablesAnimations = true
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .cafeOpenMainWindow)) { _ in
            openWindow(id: "main")
            NSApp.activate(ignoringOtherApps: true)
        }
        .onReceive(NotificationCenter.default.publisher(for: .cafeShowAbout)) { _ in
            showAbout = true
        }
        .onReceive(NotificationCenter.default.publisher(for: .cafeShowSettings)) { _ in
            showSettings = true
        }
    }

    private var isOnScreen: Bool {
        appState.isWindowVisible && appState.isScreenAvailable
    }
}

// MARK: - Idle setup

private struct SetupSessionView: View {
    @EnvironmentObject private var appState: AppState

    @State private var stir = CupStir()

    var body: some View {
        VStack(spacing: 0) {
            CoffeeCupView(
                fill: 1,
                smoke: true,
                active: false,
                stir: stir,
                paused: !appState.isWindowVisible || !appState.isScreenAvailable
            )
            .frame(height: 262)
            .overlay(alignment: .bottom) {
                // Only the glass itself takes the tap; the room around it still drags the window.
                Color.clear
                    .frame(width: 150, height: 160)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        stir.push(-stir.direction)
                        Haptics.choice()
                    }
                    .help("Give it a stir")
            }

            DurationReadout(hours: appState.hours, minutes: appState.minutes)

            Text(appState.isInfiniteSelection ? "UNTIL YOU STOP" : "DURATION")
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .tracking(1.8)
                .foregroundStyle(CafeTheme.inkMuted)
                .contentTransition(.interpolate)
                .animation(.snappy(duration: 0.25), value: appState.isInfiniteSelection)
                .padding(.top, 1)

            PresetBar()
                .padding(.horizontal, CafeMetrics.sideMargin)
                .padding(.top, 17)

            DurationPanel()
                .padding(.horizontal, CafeMetrics.sideMargin)
                .padding(.top, 11)

            ActivateButton(isActive: false) {
                appState.toggle()
            }
            .keyboardShortcut(.defaultAction)
            .padding(.horizontal, CafeMetrics.sideMargin)
            .padding(.top, 14)

            Spacer(minLength: 4)

            CreditsFooter()
                .padding(.bottom, 9)
        }
        .onChange(of: appState.durationSeconds) { before, after in
            // A new measure of coffee: the surface is pushed the way the duration went.
            stir.push(after > before ? 1 : -1)
        }
    }
}

// MARK: - Already-active / running session

private struct ActiveSessionView: View {
    @EnvironmentObject private var appState: AppState

    @State private var stir = CupStir()

    var body: some View {
        VStack(spacing: 0) {
            CoffeeCupView(
                // A timed cup derives its level from `sessionEnd` per frame; passing the
                // per-second fill too would re-render it on every tick, even while the
                // window is ordered out.
                fill: appState.endDate == nil ? CGFloat(appState.fillLevel) : 1,
                smoke: appState.shouldShowSmoke,
                active: true,
                sessionEnd: appState.endDate,
                sessionLength: appState.totalSeconds,
                stir: stir,
                paused: !appState.isWindowVisible || !appState.isScreenAvailable
            )
            .frame(height: 346)
            .overlay(alignment: .bottom) {
                Color.clear
                    .frame(width: 195, height: 212)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        stir.push(-stir.direction)
                        Haptics.choice()
                    }
            }

            StatusCard()
                .padding(.horizontal, CafeMetrics.sideMargin)
                .padding(.top, 12)

            ActivateButton(isActive: true) {
                appState.toggle()
            }
            .padding(.horizontal, CafeMetrics.sideMargin)
            .padding(.top, 16)

            Spacer(minLength: 4)

            CreditsFooter()
                .padding(.bottom, 9)
        }
    }
}

/// What is going on right now: awake, how long is left, and until when.
private struct StatusCard: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 7) {
                Circle()
                    .fill(CafeTheme.amber)
                    .frame(width: 6, height: 6)
                    .shadow(color: CafeTheme.amber.opacity(0.9), radius: 5)
                Text("AWAKE")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .tracking(2.4)
                    .foregroundStyle(CafeTheme.amber)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 5)
            .background(Capsule().fill(CafeTheme.amber.opacity(0.13)))
            .overlay(Capsule().strokeBorder(CafeTheme.amber.opacity(0.22), lineWidth: 0.6))

            CountdownReadout(text: appState.remainingDisplay)

            Text(caption)
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundStyle(CafeTheme.inkMuted)

            if !appState.isUnlimited {
                progressBar
                    .padding(.top, 8)
            }
        }
        .padding(.horizontal, 22)
        .padding(.top, 16)
        .padding(.bottom, 18)
        .frame(maxWidth: .infinity)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
    }

    private var caption: String {
        guard !appState.isUnlimited, let end = appState.endDate else { return "Until you stop it" }
        return "Until \(end.formatted(date: .omitted, time: .shortened))"
    }

    private var progressBar: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.10))
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [CafeTheme.coffeeHighlight, CafeTheme.amber],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: max(4, geo.size.width * appState.fillLevel))
                    .shadow(color: CafeTheme.amber.opacity(0.35), radius: 4)
            }
        }
        .frame(height: 4)
        // No animation on purpose: a second moves the bar by a fraction of a point, and
        // gliding across it would keep the window animating at the display's rate.
        .accessibilityHidden(true)
    }
}

#Preview("Setup") {
    ContentView()
        .environmentObject(AppState())
}
