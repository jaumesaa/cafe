#if DEBUG || CAFE_TESTHOOKS
import AppKit
import Darwin

/// Development-only hooks, driven by environment variables, to look at the window, to
/// press its controls and to measure a running session without anyone at the mouse.
/// Compiled out of release builds.
///
///   CAFE_HOURS / CAFE_MINUTES   preset the duration
///   CAFE_AUTOSTART=1            start a session right after launch
///   CAFE_REOPEN=1               bring the window back after the autostart (active view)
///   CAFE_ACTIVATE=1             ask to become the front app
///   CAFE_ABOUT=1                open the About sheet
///   CAFE_SETTINGS=1             open the Settings sheet
///   CAFE_ICONS=<folder>         write the menu-bar cup, enlarged, in both styles and at
///                               several levels, then quit
///   CAFE_HOLD_SLIDER=Minutes    show that slider as if it were being dragged
///   CAFE_SCRIPT=<steps>         mouse steps in window points from the top-left corner,
///                               e.g. "click 162 371; drag 192 524 290 524; wait 1"
///   CAFE_SNAPSHOT=<file.png>    write a picture of the app's own window, then quit
///   CAFE_SNAPSHOT_DELAY=<s>     seconds to wait before the picture (default 2)
///
/// The state after the script is printed to stderr.
@MainActor
enum DebugHooks {
    static func run() {
        // The app state is created with the first scene; give it a moment.
        after(0.3) { apply() }
    }

    private static func apply() {
        let env = ProcessInfo.processInfo.environment
        guard let state = AppState.shared else { return }

        if let hours = env["CAFE_HOURS"].flatMap(Int.init) { state.hours = hours }
        if let minutes = env["CAFE_MINUTES"].flatMap(Int.init) { state.minutes = minutes }

        var delay: TimeInterval = 0.6
        if env["CAFE_AUTOSTART"] == "1" {
            after(delay) { state.start() }
            delay += 1.2
            if env["CAFE_REOPEN"] == "1" {
                after(delay) { state.showMainWindow() }
                delay += 0.6
            }
        }
        if env["CAFE_ACTIVATE"] == "1" {
            after(delay) { NSApp.activate(ignoringOtherApps: true) }
            delay += 0.5
        }
        if env["CAFE_ABOUT"] == "1" {
            after(delay) { NotificationCenter.default.post(name: .cafeShowAbout, object: nil) }
        }
        if env["CAFE_SETTINGS"] == "1" {
            after(delay) { NotificationCenter.default.post(name: .cafeShowSettings, object: nil) }
        }
        if let folder = env["CAFE_ICONS"] {
            dumpIcons(to: folder)
            exit(0)
        }
        if let script = env["CAFE_SCRIPT"] {
            delay += 0.4
            delay = play(script, startingAt: delay)
            after(delay + 0.5) { report(state) }
        }
        if let path = env["CAFE_SNAPSHOT"] {
            let wait = env["CAFE_SNAPSHOT_DELAY"].flatMap(TimeInterval.init) ?? 2
            after(delay + wait) {
                snapshot(to: path)
                exit(0)
            }
        }
    }

    private static func after(_ delay: TimeInterval, _ work: @escaping @MainActor () -> Void) {
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            MainActor.assumeIsolated(work)
        }
    }

    private static var mainWindow: NSWindow? {
        NSApp.windows.first { $0.identifier?.rawValue == "main" || $0.title == "cafe" }
    }

    private static func log(_ text: String) {
        FileHandle.standardError.write(Data((text + "\n").utf8))
    }

    private static func report(_ state: AppState) {
        let frame = mainWindow.map { "\($0.frame) visible=\($0.isVisible)" } ?? "none"
        log("state: hours=\(state.hours) minutes=\(state.minutes) active=\(state.isActive) unlimited=\(state.isUnlimited) window=\(frame) sheet=\(mainWindow?.attachedSheet != nil)")
    }

    // MARK: Mouse script

    /// Queues the steps and returns the time the last one ends.
    private static func play(_ script: String, startingAt start: TimeInterval) -> TimeInterval {
        var time = start
        for step in script.split(separator: ";") {
            let words = step.split(separator: " ").map(String.init)
            let numbers = words.dropFirst().compactMap(Double.init)
            switch words.first {
            case "click" where numbers.count == 2:
                let point = CGPoint(x: numbers[0], y: numbers[1])
                mouse(.leftMouseDown, at: point, after: time)
                mouse(.leftMouseUp, at: point, after: time + 0.08)
                time += 0.7
            case "drag" where numbers.count == 4:
                let from = CGPoint(x: numbers[0], y: numbers[1])
                let to = CGPoint(x: numbers[2], y: numbers[3])
                mouse(.leftMouseDown, at: from, after: time)
                let moves = 10
                for i in 1...moves {
                    let t = CGFloat(i) / CGFloat(moves)
                    let point = CGPoint(x: from.x + (to.x - from.x) * t, y: from.y + (to.y - from.y) * t)
                    mouse(.leftMouseDragged, at: point, after: time + 0.04 * Double(i))
                }
                mouse(.leftMouseUp, at: to, after: time + 0.04 * Double(moves) + 0.08)
                time += 1.2
            case "wait" where numbers.count == 1:
                time += numbers[0]
            default:
                log("script: cannot read step \"\(step)\"")
            }
        }
        return time
    }

    /// Posted to the event queue (not sent straight to the window), so a tracking loop
    /// that the press starts still gets the release.
    private static func mouse(_ type: NSEvent.EventType, at point: CGPoint, after delay: TimeInterval) {
        after(delay) {
            guard let window = mainWindow?.attachedSheet ?? mainWindow else { return }
            let location = CGPoint(x: point.x, y: window.frame.height - point.y)
            guard let event = NSEvent.mouseEvent(
                with: type,
                location: location,
                modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber,
                context: nil,
                eventNumber: 0,
                clickCount: 1,
                pressure: type == .leftMouseUp ? 0 : 1
            ) else { return }
            NSApp.postEvent(event, atStart: false)
        }
    }

    // MARK: Menu-bar icon

    /// The cup at 8× on a strip of light and of dark menu bar, to judge its shape.
    private static func dumpIcons(to folder: String) {
        let renderer = CupStatusIconRenderer()
        let levels: [Double] = [1, 0.75, 0.5, 0.25, 0]
        let cell: CGFloat = 176
        for style in MenuBarIconStyle.allCases {
            for dark in [false, true] {
                let size = NSSize(width: cell * CGFloat(levels.count), height: cell)
                let sheet = NSImage(size: size)
                sheet.lockFocus()
                (dark ? NSColor(white: 0.13, alpha: 1) : NSColor(white: 0.90, alpha: 1)).setFill()
                NSRect(origin: .zero, size: size).fill()
                NSAppearance(named: dark ? .darkAqua : .aqua)?.performAsCurrentDrawingAppearance {
                    for (index, level) in levels.enumerated() {
                        let icon = renderer.image(size: NSSize(width: cell, height: cell), fillLevel: level, style: style)
                        let rect = NSRect(x: cell * CGFloat(index), y: 0, width: cell, height: cell)
                        if icon.isTemplate {
                            // What the menu bar does with a template: its own colour through the shape.
                            let tinted = NSImage(size: rect.size, flipped: false) { bounds in
                                icon.draw(in: bounds)
                                (dark ? NSColor.white : NSColor.black).set()
                                bounds.fill(using: .sourceAtop)
                                return true
                            }
                            tinted.draw(in: rect)
                        } else {
                            icon.draw(in: rect)
                        }
                    }
                }
                sheet.unlockFocus()
                guard let tiff = sheet.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
                      let png = rep.representation(using: .png, properties: [:]) else { continue }
                try? png.write(to: URL(fileURLWithPath: "\(folder)/icon-\(style.rawValue)-\(dark ? "dark" : "light").png"))
            }
        }
    }

    // MARK: Picture

    /// The app's own window, composited by the window server (so the glass is real).
    private static func snapshot(to path: String) {
        let windows = NSApp.windows.filter { $0.isVisible && $0.frame.width > 100 }
        // A sheet is its own window; picture it when there is one.
        guard let window = windows.first(where: { $0.isSheet }) ?? mainWindow.flatMap({ $0.isVisible ? $0 : nil }) ?? windows.first else {
            let all = NSApp.windows.map { "\($0.identifier?.rawValue ?? "-") visible=\($0.isVisible) \($0.frame)" }
            log("snapshot: no window among \(all)")
            return
        }
        guard let image = windowImage(window) else {
            log("snapshot: capture failed")
            return
        }
        let rep = NSBitmapImageRep(cgImage: image)
        guard let data = rep.representation(using: .png, properties: [:]) else { return }
        try? data.write(to: URL(fileURLWithPath: path))
    }

    private static func windowImage(_ window: NSWindow) -> CGImage? {
        typealias CreateImage = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
        guard let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGWindowListCreateImage") else {
            return nil
        }
        let create = unsafeBitCast(symbol, to: CreateImage.self)
        // optionIncludingWindow; boundsIgnoreFraming | bestResolution
        return create(.null, 1 << 3, UInt32(window.windowNumber), 1 | (1 << 3))?.takeRetainedValue()
    }
}
#endif
