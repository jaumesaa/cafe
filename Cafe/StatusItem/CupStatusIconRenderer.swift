import AppKit

/// How the cup in the menu bar is drawn.
enum MenuBarIconStyle: String, CaseIterable, Sendable {
    /// One colour, the menu bar's own: it sits among the other icons like one of them.
    case monochrome
    /// The coffee in its browns.
    case color

    private static let defaultsKey = "menuBarIconStyle"

    static var saved: MenuBarIconStyle {
        get { UserDefaults.standard.string(forKey: defaultsKey).flatMap(MenuBarIconStyle.init) ?? .monochrome }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: defaultsKey) }
    }
}

/// The coffee cup of the menu bar: a cup on its saucer, drawn by hand for 22 × 22 points,
/// whose coffee goes down as the session runs out. It is a still picture — nothing in it
/// moves on its own, so it is drawn again only when the level changes.
final class CupStatusIconRenderer {
    /// The grid the cup is designed on; any other size is this one scaled.
    static let designSize: CGFloat = 22

    func image(size: NSSize, fillLevel: Double, style: MenuBarIconStyle) -> NSImage {
        let fill = CGFloat(max(0, min(1, fillLevel)))
        let image = NSImage(size: size, flipped: true) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            let scale = min(rect.width, rect.height) / Self.designSize
            ctx.saveGState()
            ctx.scaleBy(x: scale, y: scale)
            Self.draw(in: ctx, fillLevel: fill, style: style)
            ctx.restoreGState()
            return true
        }
        // A template image takes the colour the menu bar gives every other icon (and its
        // highlight when the menu is open); only its shape matters.
        image.isTemplate = style == .monochrome
        return image
    }

    private static func draw(in ctx: CGContext, fillLevel: CGFloat, style: MenuBarIconStyle) {
        let ink: CGColor = style == .monochrome
            ? NSColor.black.cgColor
            : NSColor.labelColor.cgColor

        // The cup: straight rim, sides that close in a little, a round bottom.
        let top: CGFloat = 4.6
        let bottom: CGFloat = 15.4
        let left: CGFloat = 3.4
        let right: CGFloat = 14.4
        let body = CGMutablePath()
        body.move(to: CGPoint(x: left, y: top))
        body.addLine(to: CGPoint(x: right, y: top))
        body.addLine(to: CGPoint(x: right - 0.7, y: bottom - 3.4))
        body.addQuadCurve(to: CGPoint(x: right - 3.9, y: bottom), control: CGPoint(x: right - 1.0, y: bottom))
        body.addLine(to: CGPoint(x: left + 3.9, y: bottom))
        body.addQuadCurve(to: CGPoint(x: left + 0.7, y: bottom - 3.4), control: CGPoint(x: left + 1.0, y: bottom))
        body.closeSubpath()

        // The coffee sits inside the wall with a hair of air around it, so that in one
        // colour the cup and what is in it still read as two things.
        let inset: CGFloat = 1.75
        let cavityTop = top + inset
        let cavityBottom = bottom - inset
        let cavity = CGMutablePath()
        cavity.move(to: CGPoint(x: left + inset, y: cavityTop))
        cavity.addLine(to: CGPoint(x: right - inset, y: cavityTop))
        cavity.addLine(to: CGPoint(x: right - inset - 0.5, y: cavityBottom - 2.0))
        cavity.addQuadCurve(to: CGPoint(x: right - inset - 2.6, y: cavityBottom), control: CGPoint(x: right - inset - 0.7, y: cavityBottom))
        cavity.addLine(to: CGPoint(x: left + inset + 2.6, y: cavityBottom))
        cavity.addQuadCurve(to: CGPoint(x: left + inset + 0.5, y: cavityBottom - 2.0), control: CGPoint(x: left + inset + 0.7, y: cavityBottom))
        cavity.closeSubpath()

        if fillLevel > 0.02 {
            let surface = cavityBottom - (cavityBottom - cavityTop) * fillLevel
            ctx.saveGState()
            ctx.addPath(cavity)
            ctx.clip()
            let liquid = CGRect(x: left, y: surface, width: right - left, height: cavityBottom - surface + 1)
            switch style {
            case .monochrome:
                ctx.setFillColor(ink)
                ctx.fill(liquid)
            case .color:
                ctx.clip(to: liquid)
                let colors = [
                    NSColor(calibratedRed: 0.62, green: 0.39, blue: 0.20, alpha: 1).cgColor,
                    NSColor(calibratedRed: 0.36, green: 0.20, blue: 0.10, alpha: 1).cgColor
                ]
                if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray, locations: [0, 1]) {
                    ctx.drawLinearGradient(
                        gradient,
                        start: CGPoint(x: 0, y: surface),
                        end: CGPoint(x: 0, y: cavityBottom),
                        options: [.drawsAfterEndLocation]
                    )
                }
                // A line of crema on top.
                ctx.setFillColor(NSColor(calibratedRed: 0.88, green: 0.69, blue: 0.45, alpha: 1).cgColor)
                ctx.fill(CGRect(x: left, y: surface, width: right - left, height: 1.1))
            }
            ctx.restoreGState()
        }

        // One stroke for the cup, its handle and the saucer: where the lines meet they
        // are painted once, so a translucent ink never doubles up.
        let handle = CGMutablePath()
        handle.move(to: CGPoint(x: right - 0.1, y: top + 2.3))
        handle.addCurve(
            to: CGPoint(x: right - 0.6, y: top + 7.6),
            control1: CGPoint(x: right + 4.6, y: top + 1.7),
            control2: CGPoint(x: right + 4.4, y: top + 7.8)
        )
        ctx.setStrokeColor(ink)
        ctx.setLineJoin(.round)
        ctx.setLineCap(.round)
        ctx.setLineWidth(1.35)
        ctx.addPath(body)
        ctx.addPath(handle)
        ctx.move(to: CGPoint(x: 2.3, y: 18.1))
        ctx.addLine(to: CGPoint(x: 15.5, y: 18.1))
        ctx.strokePath()
    }
}
