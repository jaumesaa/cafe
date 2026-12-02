import SwiftUI

/// A nudge to the coffee. `count` changes with every nudge; `direction` is the way it was
/// pushed (+1 to the right, -1 to the left).
struct CupStir: Equatable {
    var count = 0
    var direction: CGFloat = 1

    mutating func push(_ direction: CGFloat) {
        count += 1
        self.direction = direction
    }
}

/// The coffee's own motion, carried from frame to frame, so that nudges add up instead of
/// starting the animation again: the surface rocks like a liquid (a damped spring) and
/// trembles while it is being disturbed, and both die down by themselves.
@MainActor
final class CupMotion {
    /// How far the surface is raised at the right wall, in points (negative: at the left).
    private(set) var tilt: CGFloat = 0
    /// 0…1: how disturbed the surface is. Follows the nudges smoothly, never in steps.
    private(set) var agitation: CGFloat = 0

    private var tiltVelocity: CGFloat = 0
    private var energy: CGFloat = 0
    private var lastTime: TimeInterval?

    func push(_ direction: CGFloat) {
        tiltVelocity = max(-70, min(70, tiltVelocity + direction * 26))
        energy = min(1, energy + 0.30)
    }

    func advance(to time: TimeInterval) {
        defer { lastTime = time }
        guard let lastTime else { return }
        // A pause (hidden window, a stalled frame) never turns into a jump.
        var remaining = CGFloat(min(0.1, max(0, time - lastTime)))
        let omega: CGFloat = 2 * .pi * 1.25
        let damping: CGFloat = 0.16
        while remaining > 0 {
            let dt = min(remaining, 1.0 / 120.0)
            remaining -= dt
            tiltVelocity += (-omega * omega * tilt - 2 * damping * omega * tiltVelocity) * dt
            tilt += tiltVelocity * dt
            energy *= exp(-1.6 * dt)
            agitation += (energy - agitation) * (1 - exp(-9 * dt))
        }
    }
}

/// The hero: a double-walled glass of coffee. The coffee is the session — it drains as
/// the time runs out and steams while it is fresh.
struct CoffeeCupView: View {
    var fill: CGFloat
    var smoke: Bool
    var active: Bool
    /// End of a timed session and its length. When set, the liquid level is derived
    /// from the clock on every frame, so it drains smoothly without the app state
    /// having to publish a new value for each frame.
    var sessionEnd: Date? = nil
    var sessionLength: TimeInterval = 0
    /// Nudges from outside (a tap, the duration changing): the coffee rocks and settles.
    var stir = CupStir()
    /// Stops the per-frame redraw entirely (window hidden or covered).
    var paused: Bool = false

    /// When `smoke` last changed, so the steam fades in and out instead of popping.
    @State private var steamChangedAt = Date.distantPast
    @State private var motion = CupMotion()
    /// True for a few seconds after a nudge: the cup then draws at the display's pace.
    @State private var lively = false
    @State private var calmDown: Task<Void, Never>?

    var body: some View {
        TimelineView(.animation(minimumInterval: lively ? 1.0 / 60.0 : 1.0 / 30.0, paused: paused)) { timeline in
            let now = timeline.date
            let time = now.timeIntervalSinceReferenceDate
            let _ = motion.advance(to: time)
            let frame = CupFrame(
                time: time,
                fill: liveFill(at: now),
                steam: steamAmount(at: now),
                tilt: motion.tilt,
                agitation: motion.agitation,
                active: active
            )
            Canvas { context, size in
                CupPainter(frame: frame, size: size).draw(in: context)
            }
        }
        .onChange(of: smoke) {
            steamChangedAt = Date()
        }
        .onChange(of: stir) {
            motion.push(stir.direction)
            wake()
        }
        .onDisappear {
            calmDown?.cancel()
        }
        .accessibilityHidden(true)
    }

    /// Smooth frames while the coffee moves, back to the calm pace once it has settled.
    private func wake() {
        lively = true
        calmDown?.cancel()
        calmDown = Task {
            try? await Task.sleep(for: .seconds(4))
            if !Task.isCancelled {
                lively = false
            }
        }
    }

    private func liveFill(at date: Date) -> CGFloat {
        guard let sessionEnd, sessionLength > 0 else { return fill }
        return CGFloat(max(0, min(1, sessionEnd.timeIntervalSince(date) / sessionLength)))
    }

    private func steamAmount(at date: Date) -> CGFloat {
        let progress = max(0, min(1, date.timeIntervalSince(steamChangedAt) / 0.9))
        let eased = progress * progress * (3 - 2 * progress)
        return CGFloat(smoke ? eased : 1 - eased)
    }
}

/// Everything one frame of the cup depends on.
private struct CupFrame {
    var time: TimeInterval
    var fill: CGFloat
    var steam: CGFloat
    var tilt: CGFloat
    var agitation: CGFloat
    var active: Bool
}

/// Draws the cup. Only the steam is blurred, as one layer; everything else is plain
/// fills and gradients, so a frame stays cheap.
private struct CupPainter {
    let frame: CupFrame
    let cup: CGRect

    init(frame: CupFrame, size: CGSize) {
        self.frame = frame
        let height = size.height * 0.58
        let width = height * 0.90
        cup = CGRect(
            x: (size.width - width) / 2,
            y: size.height * 0.345,
            width: width,
            height: height
        )
    }

    /// A point in the cup's own 0…1 space.
    private func p(_ u: CGFloat, _ v: CGFloat) -> CGPoint {
        CGPoint(x: cup.minX + cup.width * u, y: cup.minY + cup.height * v)
    }

    func draw(in context: GraphicsContext) {
        drawHalo(context)
        drawTable(context)
        drawGlass(context)
        drawLiquid(context)
        drawEdges(context)
        drawReflections(context)
        if frame.steam > 0.01 {
            drawSteam(context)
        }
    }

    // MARK: Shape

    /// The outside of the glass, open at the top.
    private var outerEdge: Path {
        var path = Path()
        path.move(to: p(0.045, 0.04))
        path.addCurve(to: p(0.5, 0.985), control1: p(-0.035, 0.44), control2: p(0.07, 0.985))
        path.addCurve(to: p(0.955, 0.04), control1: p(0.93, 0.985), control2: p(1.035, 0.44))
        return path
    }

    /// The inner wall: where the coffee is.
    private var cavityEdge: Path {
        var path = Path()
        path.move(to: p(0.115, 0.05))
        path.addCurve(to: p(0.5, 0.895), control1: p(0.045, 0.42), control2: p(0.14, 0.895))
        path.addCurve(to: p(0.885, 0.05), control1: p(0.86, 0.895), control2: p(0.955, 0.42))
        return path
    }

    private func closed(_ edge: Path) -> Path {
        var path = edge
        path.closeSubpath()
        return path
    }

    private var rim: CGRect {
        let height = cup.height * 0.05
        return CGRect(
            x: cup.minX + cup.width * 0.045,
            y: cup.minY + cup.height * 0.04 - height / 2,
            width: cup.width * 0.91,
            height: height
        )
    }

    // MARK: Light around the cup

    private func drawHalo(_ context: GraphicsContext) {
        let breath = 0.5 + 0.5 * sin(frame.time * 1.1)
        let strength = (frame.active ? 0.34 : 0.22) + 0.05 * breath * Double(frame.steam)
        let center = p(0.5, 0.38)
        // Kept inside the canvas, so it fades out instead of being cut at an edge.
        let radius = cup.width * 0.80
        context.fill(
            Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)),
            with: .radialGradient(
                Gradient(stops: [
                    .init(color: CafeTheme.glow.opacity(strength), location: 0),
                    .init(color: CafeTheme.glow.opacity(strength * 0.45), location: 0.45),
                    .init(color: .clear, location: 1)
                ]),
                center: center,
                startRadius: 0,
                endRadius: radius
            )
        )
    }

    /// The shadow under the glass and the warm light the coffee throws on the table.
    private func drawTable(_ context: GraphicsContext) {
        softEllipse(context, center: p(0.5, 1.0), radiusX: cup.width * 0.56, radiusY: cup.height * 0.075,
                    color: .black.opacity(0.62))
        softEllipse(context, center: p(0.5, 1.015), radiusX: cup.width * 0.40, radiusY: cup.height * 0.045,
                    color: CafeTheme.amber.opacity(0.10 + 0.20 * Double(frame.fill)))
    }

    /// An ellipse that fades out to nothing — a blur without the blur filter.
    private func softEllipse(_ context: GraphicsContext, center: CGPoint, radiusX: CGFloat, radiusY: CGFloat, color: Color) {
        var ctx = context
        ctx.translateBy(x: center.x, y: center.y)
        ctx.scaleBy(x: 1, y: radiusY / radiusX)
        ctx.fill(
            Path(ellipseIn: CGRect(x: -radiusX, y: -radiusX, width: radiusX * 2, height: radiusX * 2)),
            with: .radialGradient(
                Gradient(stops: [
                    .init(color: color, location: 0),
                    .init(color: color.opacity(0.5), location: 0.45),
                    .init(color: .clear, location: 1)
                ]),
                center: .zero,
                startRadius: 0,
                endRadius: radiusX
            )
        )
    }

    // MARK: Glass

    private func drawGlass(_ context: GraphicsContext) {
        // The outer wall: brighter where it turns away from us.
        context.fill(
            closed(outerEdge),
            with: .linearGradient(
                Gradient(stops: [
                    .init(color: .white.opacity(0.24), location: 0),
                    .init(color: .white.opacity(0.09), location: 0.10),
                    .init(color: .white.opacity(0.04), location: 0.45),
                    .init(color: .white.opacity(0.08), location: 0.88),
                    .init(color: .white.opacity(0.19), location: 1)
                ]),
                startPoint: p(0, 0.5),
                endPoint: p(1, 0.5)
            )
        )
        // The air inside reads a little darker than the room.
        context.fill(closed(cavityEdge), with: .color(.black.opacity(0.22)))
        // Light that came down through the coffee, caught in the thick base.
        softEllipse(context, center: p(0.5, 0.94), radiusX: cup.width * 0.26, radiusY: cup.height * 0.028,
                    color: CafeTheme.amber.opacity(0.42 * min(1, Double(frame.fill) * 3)))
    }

    private func drawEdges(_ context: GraphicsContext) {
        context.stroke(cavityEdge, with: .color(.white.opacity(0.20)), lineWidth: 1)
        context.stroke(
            outerEdge,
            with: .linearGradient(
                Gradient(colors: [.white.opacity(0.85), .white.opacity(0.30), .white.opacity(0.55)]),
                startPoint: p(0, 0),
                endPoint: p(1, 1)
            ),
            style: StrokeStyle(lineWidth: 1.6, lineCap: .round)
        )
        // The lip: the far side faint, the near side bright.
        context.fill(Path(ellipseIn: rim), with: .color(.white.opacity(0.035)))
        context.stroke(Path(ellipseIn: rim), with: .color(.white.opacity(0.30)), lineWidth: 1)
        var near = Path()
        near.addArc(
            center: .zero, radius: 1,
            startAngle: .degrees(12), endAngle: .degrees(168), clockwise: false,
            transform: CGAffineTransform(translationX: rim.midX, y: rim.midY)
                .scaledBy(x: rim.width / 2, y: rim.height / 2)
        )
        context.stroke(near, with: .color(.white.opacity(0.75)), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
    }

    /// Light running down the two walls of the glass, in the gap between them.
    private func drawReflections(_ context: GraphicsContext) {
        wallLight(context, from: p(0.065, 0.14), control: p(0.0, 0.50), to: p(0.135, 0.80),
                  strength: 0.46, width: cup.width * 0.028)
        wallLight(context, from: p(0.935, 0.16), control: p(1.0, 0.50), to: p(0.875, 0.78),
                  strength: 0.20, width: cup.width * 0.020)
    }

    private func wallLight(_ context: GraphicsContext, from: CGPoint, control: CGPoint, to: CGPoint, strength: Double, width: CGFloat) {
        var path = Path()
        path.move(to: from)
        path.addQuadCurve(to: to, control: control)
        context.stroke(
            path,
            with: .linearGradient(
                Gradient(stops: [
                    .init(color: .clear, location: 0),
                    .init(color: .white.opacity(strength), location: 0.22),
                    .init(color: .white.opacity(strength * 0.55), location: 0.68),
                    .init(color: .clear, location: 1)
                ]),
                startPoint: from,
                endPoint: to
            ),
            style: StrokeStyle(lineWidth: width, lineCap: .round)
        )
    }

    // MARK: Coffee

    private func drawLiquid(_ context: GraphicsContext) {
        let fill = max(0, min(1, frame.fill))
        guard fill > 0.004 else { return }

        let cavity = closed(cavityEdge)
        let bounds = cavity.boundingRect
        let restY = bounds.maxY - bounds.height * 0.86 * fill

        func surface(_ offset: CGFloat) -> Path {
            var path = Path()
            let steps = 28
            for i in 0...steps {
                let x = bounds.minX + bounds.width * CGFloat(i) / CGFloat(steps)
                let point = CGPoint(x: x, y: surfaceY(at: x, restY: restY, bounds: bounds) + offset)
                if i == 0 {
                    path.move(to: point)
                } else {
                    path.addLine(to: point)
                }
            }
            return path
        }

        var liquid = surface(0)
        liquid.addLine(to: CGPoint(x: bounds.maxX, y: bounds.maxY + 4))
        liquid.addLine(to: CGPoint(x: bounds.minX, y: bounds.maxY + 4))
        liquid.closeSubpath()

        var ctx = context
        ctx.clip(to: cavity)
        ctx.fill(
            liquid,
            with: .linearGradient(
                Gradient(stops: [
                    .init(color: CafeTheme.coffeeHighlight, location: 0),
                    .init(color: CafeTheme.coffee, location: 0.22),
                    .init(color: CafeTheme.espresso, location: 1)
                ]),
                startPoint: CGPoint(x: bounds.midX, y: restY),
                endPoint: CGPoint(x: bounds.midX, y: bounds.maxY)
            )
        )
        // Round it: dark where the glass curves away, a soft light left of centre.
        ctx.fill(
            liquid,
            with: .linearGradient(
                Gradient(stops: [
                    .init(color: .black.opacity(0.34), location: 0),
                    .init(color: .clear, location: 0.20),
                    .init(color: .white.opacity(0.07), location: 0.32),
                    .init(color: .clear, location: 0.52),
                    .init(color: .black.opacity(0.32), location: 1)
                ]),
                startPoint: CGPoint(x: bounds.minX, y: bounds.midY),
                endPoint: CGPoint(x: bounds.maxX, y: bounds.midY)
            )
        )
        // Crema, melting into the coffee below it, with a line of foam on top.
        var body = ctx
        body.clip(to: liquid)
        body.stroke(surface(9), with: .color(CafeTheme.crema.opacity(0.28)), lineWidth: 7)
        body.stroke(surface(3.5), with: .color(CafeTheme.crema.opacity(0.92)), lineWidth: 7)
        body.stroke(surface(0.9), with: .color(CafeTheme.foam.opacity(0.62)), lineWidth: 1.3)
    }

    private func surfaceY(at x: CGFloat, restY: CGFloat, bounds: CGRect) -> CGFloat {
        let t = frame.time
        let k = Double(x - bounds.minX)
        let agitation = Double(frame.agitation)
        // The waves never restart: their phase runs on the clock and only their size
        // follows how disturbed the coffee is.
        let amplitude = 1.2 + 3.0 * agitation
        let ripple = sin(t * 2.1 + k * 0.085) * amplitude + sin(t * 1.3 + k * 0.16) * amplitude * 0.5
        let tremble = sin(t * 11.0 + k * 0.31) * 0.9 * agitation
        let side = (x - bounds.midX) / (bounds.width / 2)
        return restY + CGFloat(ripple + tremble) + frame.tilt * side
    }

    // MARK: Steam

    private func drawSteam(_ context: GraphicsContext) {
        let top = cup.minY + cup.height * 0.03
        let amount = Double(frame.steam)
        var blurred = context
        blurred.addFilter(.blur(radius: cup.width * 0.032))
        blurred.drawLayer { layer in
            for wisp in 0..<3 {
                let phase = Double(wisp) * 2.1
                let rise = cup.height * CGFloat(0.44 + 0.07 * sin(frame.time * 0.55 + phase))
                let baseX = cup.midX + cup.width * (CGFloat(wisp) - 1) * 0.17
                var path = Path()
                path.move(to: CGPoint(x: baseX, y: top))
                let segments = 22
                for i in 1...segments {
                    let s = Double(i) / Double(segments)
                    let sway = sin(s * 4.4 - frame.time * 0.9 + phase) * (2 + 12 * s)
                        + sin(frame.time * 0.5 + phase) * 5 * s
                    path.addLine(to: CGPoint(x: baseX + CGFloat(sway), y: top - rise * CGFloat(s)))
                }
                let strength = (wisp == 1 ? 0.44 : 0.31) * amount
                layer.stroke(
                    path,
                    with: .linearGradient(
                        Gradient(stops: [
                            .init(color: .clear, location: 0),
                            .init(color: .white.opacity(strength), location: 0.28),
                            .init(color: .white.opacity(strength * 0.7), location: 0.62),
                            .init(color: .clear, location: 1)
                        ]),
                        startPoint: CGPoint(x: baseX, y: top),
                        endPoint: CGPoint(x: baseX, y: top - rise)
                    ),
                    style: StrokeStyle(lineWidth: cup.width * (wisp == 1 ? 0.055 : 0.042), lineCap: .round, lineJoin: .round)
                )
            }
        }
    }
}
