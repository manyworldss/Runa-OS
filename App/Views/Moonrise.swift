import SwiftUI

/// The moon coming up behind the land, in a theme's own sky: the app icon as a background.
/// Behind the block at the top of Today, and on each theme's tile in Settings.
/// Four plain shapes, so it costs nothing to scroll.
struct Moonrise: View {
    /// 0: just showing. 1: clear of the horizon.
    let up: Double
    var sky = AccentStore.shared.accent.sky

    var body: some View {
        ZStack(alignment: .top) {
            LinearGradient(stops: [.init(color: color(sky.top), location: 0), .init(color: color(sky.middle), location: 0.6),
                                   .init(color: color(sky.horizon), location: 0.86)], startPoint: .top, endPoint: .bottom)
                .frame(height: 84)
            Circle()
                .fill(color(sky.moon))
                .frame(width: 40, height: 40)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.trailing, 34)
                .offset(y: 16 + 34 * (1 - min(max(up, 0), 1)))
            Land(rise: 22).fill(color(sky.hill)).padding(.top, 46)
            Land(rise: 18).fill(color(sky.ground)).padding(.top, 56)
        }
        .accessibilityHidden(true)
    }

    /// The same by day and at night.
    private func color(_ rgb: RGB) -> Color { Color(Shade(rgb, rgb)) }
}

/// The ground: a low hill, highest under the moon.
private struct Land: Shape {
    let rise: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY + rise))
        path.addCurve(to: CGPoint(x: rect.maxX, y: rect.minY + rise * 0.55),
                      control1: CGPoint(x: rect.width * 0.38, y: rect.minY + rise * 0.8),
                      control2: CGPoint(x: rect.width * 0.72, y: rect.minY - rise * 0.55))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}
