import SwiftUI

/// The room the cup sits in: a dark roast with a warm light behind the cup. It is a
/// still picture; the only motion is the room warming up once when a session starts.
struct AtmosphereBackground: View {
    var active: Bool = false

    var body: some View {
        ZStack {
            MeshGradient(
                width: 3,
                height: 3,
                points: [
                    [0, 0], [0.5, 0], [1, 0],
                    [0, 0.48], [0.5, 0.34], [1, 0.48],
                    [0, 1], [0.5, 1], [1, 1]
                ],
                colors: active ? Self.awake : Self.idle,
                smoothsColors: true
            )
            RadialGradient(
                colors: [.clear, .black.opacity(0.38)],
                center: UnitPoint(x: 0.5, y: 0.36),
                startRadius: 170,
                endRadius: 520
            )
        }
        .ignoresSafeArea()
        .animation(.easeInOut(duration: 1.1), value: active)
    }

    private static let idle: [Color] = [
        rgb(0.090, 0.074, 0.064), rgb(0.165, 0.110, 0.068), rgb(0.090, 0.074, 0.064),
        rgb(0.066, 0.054, 0.048), rgb(0.215, 0.135, 0.070), rgb(0.066, 0.054, 0.048),
        rgb(0.030, 0.026, 0.024), rgb(0.040, 0.033, 0.029), rgb(0.030, 0.026, 0.024)
    ]

    private static let awake: [Color] = [
        rgb(0.105, 0.078, 0.060), rgb(0.215, 0.130, 0.066), rgb(0.105, 0.078, 0.060),
        rgb(0.078, 0.058, 0.046), rgb(0.320, 0.185, 0.078), rgb(0.078, 0.058, 0.046),
        rgb(0.034, 0.028, 0.024), rgb(0.052, 0.038, 0.030), rgb(0.034, 0.028, 0.024)
    ]

    private static func rgb(_ r: Double, _ g: Double, _ b: Double) -> Color {
        Color(red: r, green: g, blue: b)
    }
}
