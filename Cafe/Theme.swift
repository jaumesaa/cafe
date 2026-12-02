import AppKit
import SwiftUI

enum CafeTheme {
    static let espresso = Color(red: 0.15, green: 0.07, blue: 0.03)
    static let coffee = Color(red: 0.40, green: 0.22, blue: 0.10)
    static let coffeeHighlight = Color(red: 0.72, green: 0.50, blue: 0.28)
    static let crema = Color(red: 0.84, green: 0.63, blue: 0.40)
    static let foam = Color(red: 0.96, green: 0.88, blue: 0.74)
    static let glow = Color(red: 0.78, green: 0.52, blue: 0.24)
    /// The accent: the primary action, the slider fill, the links.
    static let amber = Color(red: 0.96, green: 0.66, blue: 0.30)
    static let ink = Color(red: 0.95, green: 0.93, blue: 0.90)
    static let inkMuted = Color.white.opacity(0.46)
    static let stop = Color(red: 0.76, green: 0.29, blue: 0.22)
}

/// One set of springs for the whole interface, so every control moves the same way.
enum CafeMotion {
    /// A button going down under the pointer and coming back.
    static let press = Animation.spring(response: 0.24, dampingFraction: 0.60)
    /// Hover highlights and small state changes.
    static let hover = Animation.spring(response: 0.30, dampingFraction: 0.78)
    /// Shapes that travel or change size (the preset selection, the slider thumb).
    static let morph = Animation.spring(response: 0.40, dampingFraction: 0.78)
    /// Whole screens swapping.
    static let scene = Animation.spring(duration: 0.50, bounce: 0.14)
}

enum CafeMetrics {
    /// The whole window, title-bar strip included (the content draws under it).
    static let windowSize = CGSize(width: 380, height: 664)
    static let titleBarHeight: CGFloat = 32
    static let sideMargin: CGFloat = 22
}

/// Trackpad taps: one per slider step, a firmer one for a choice.
@MainActor
enum Haptics {
    static func tick() {
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
    }

    static func choice() {
        NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
    }
}

enum CafeInfo {
    static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
    }

    static let website = URL(string: "https://mainlab.es/apps/")!
}

extension Notification.Name {
    static let cafeOpenMainWindow = Notification.Name("cafeOpenMainWindow")
    static let cafeShowAbout = Notification.Name("cafeShowAbout")
    static let cafeShowSettings = Notification.Name("cafeShowSettings")
}
