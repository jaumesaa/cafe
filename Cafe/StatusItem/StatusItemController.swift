import AppKit

/// Native menu-bar status item shown only while caffeinate is active.
///
/// The cup is a still picture: nothing in it animates. Redrawing a status item is
/// expensive (every new image is laid out, rasterised and composited by the window
/// server), so the icon is set again only when what it shows changes — the coffee going
/// down by one visible step, or the style being switched.
@MainActor
final class StatusItemController: NSObject, NSMenuDelegate {
    var onStop: (() -> Void)?
    /// Told when the menu opens or closes, so the countdown only ticks while it is read.
    var onMenuVisibilityChanged: ((Bool) -> Void)?
    /// The icon was switched between one colour and the coffee's own from the menu.
    var onStyleChosen: ((MenuBarIconStyle) -> Void)?

    /// The cup interior is ~7 pt tall; finer fill steps than this are sub-pixel.
    static let fillSteps: Double = 32
    private static let iconSize = NSSize(width: 22, height: 22)

    private var statusItem: NSStatusItem?
    private let renderer = CupStatusIconRenderer()
    private var menu: NSMenu?
    private var remainingItem: NSMenuItem?
    private var colorItem: NSMenuItem?
    private var remainingTitle = "Remaining: —"

    private var currentFill: Double = 1
    private var style = MenuBarIconStyle.saved

    /// What the button currently shows; a redraw with the same key is skipped.
    private var drawnKey: FrameKey?
    private(set) var isMenuOpen = false

    private struct FrameKey: Hashable {
        var fillStep: Int
        var style: MenuBarIconStyle
    }

    func show(fillLevel: Double, remainingText: String, isUnlimited: Bool) {
        if statusItem == nil {
            let item = NSStatusBar.system.statusItem(withLength: 24)
            item.button?.imagePosition = .imageOnly
            item.button?.toolTip = "cafe — keep awake"
            statusItem = item
            buildMenu()
            item.menu = menu
        }
        currentFill = fillLevel
        setRemaining(remainingText, isUnlimited: isUnlimited)
        redraw()
    }

    func update(fillLevel: Double, remainingText: String, isUnlimited: Bool) {
        currentFill = fillLevel
        setRemaining(remainingText, isUnlimited: isUnlimited)
        redraw()
    }

    func setStyle(_ style: MenuBarIconStyle) {
        self.style = style
        colorItem?.state = style == .color ? .on : .off
        redraw()
    }

    func hide() {
        if let statusItem {
            NSStatusBar.system.removeStatusItem(statusItem)
        }
        statusItem = nil
        menu = nil
        remainingItem = nil
        colorItem = nil
        isMenuOpen = false
        drawnKey = nil
    }

    // MARK: - Icon

    private var fillStep: Int {
        Int((max(0, min(1, currentFill)) * Self.fillSteps).rounded())
    }

    private func redraw() {
        guard let button = statusItem?.button else { return }
        let key = FrameKey(fillStep: fillStep, style: style)
        guard key != drawnKey else { return }
        // The image keeps its drawing handler, so AppKit renders it for the menu bar's
        // current appearance and scale.
        button.image = renderer.image(
            size: Self.iconSize,
            fillLevel: Double(key.fillStep) / Self.fillSteps,
            style: style
        )
        drawnKey = key
    }

    // MARK: - Menu

    private func setRemaining(_ remainingText: String, isUnlimited: Bool) {
        remainingTitle = isUnlimited ? "Remaining: Unlimited" : "Remaining: \(remainingText)"
        // The title only matters while the menu is open; it is refreshed when it opens.
        if isMenuOpen, remainingItem?.title != remainingTitle {
            remainingItem?.title = remainingTitle
        }
    }

    private func buildMenu() {
        let menu = NSMenu()
        menu.delegate = self
        let remaining = NSMenuItem(title: remainingTitle, action: nil, keyEquivalent: "")
        remaining.isEnabled = false
        remaining.image = NSImage(systemSymbolName: "timer", accessibilityDescription: nil)
        remainingItem = remaining
        menu.addItem(remaining)
        menu.addItem(.separator())

        let color = NSMenuItem(title: "Color Icon", action: #selector(toggleColorAction), keyEquivalent: "")
        color.target = self
        color.state = style == .color ? .on : .off
        colorItem = color
        menu.addItem(color)
        menu.addItem(.separator())

        // Spotlight is the reopen path — the menu is for the time left, the icon and Stop.
        let stop = NSMenuItem(title: "Stop", action: #selector(stopAction), keyEquivalent: ".")
        stop.target = self
        stop.image = NSImage(systemSymbolName: "stop.fill", accessibilityDescription: nil)
        menu.addItem(stop)

        self.menu = menu
    }

    func menuWillOpen(_ menu: NSMenu) {
        isMenuOpen = true
        // Lets the owner refresh the countdown right away and tick every second.
        onMenuVisibilityChanged?(true)
        if remainingItem?.title != remainingTitle {
            remainingItem?.title = remainingTitle
        }
    }

    func menuDidClose(_ menu: NSMenu) {
        guard isMenuOpen else { return }
        isMenuOpen = false
        onMenuVisibilityChanged?(false)
    }

    @objc private func stopAction() {
        onStop?()
    }

    @objc private func toggleColorAction() {
        onStyleChosen?(style == .color ? .monochrome : .color)
    }
}
