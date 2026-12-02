import SwiftUI

/// Konsep C: Precision Volt Dial brand mark.
public struct BrandLogoView: View {
    public let size: CGFloat
    public let accentColor: Color

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var tiltX: Double = 0
    @State private var tiltY: Double = 0

    public init(size: CGFloat = 28, accentColor: Color = Color(red: 0.376, green: 0.647, blue: 0.980)) {
        self.size = size
        self.accentColor = accentColor
    }

    public var body: some View {
        let baseNavy = Color(red: 0.059, green: 0.090, blue: 0.161) // #0F1729
        let deepNavy = Color(red: 0.035, green: 0.055, blue: 0.106)
        let blueStart = Color(red: 0.114, green: 0.306, blue: 0.847) // #1D4ED8
        let blueEnd = Color(red: 0.376, green: 0.647, blue: 0.980)   // #60A5FA
        let stopWhite = Color(red: 0.973, green: 0.980, blue: 0.988) // #F8FAFC

        let strokeWidth = max(1.6, size * 0.105)
        let dialRadius = (size * 0.66) / 2
        // 270 deg dial starting at 135 deg (bottom-left) clockwise; 80% stop = 135 + 216 = 351 deg
        let stopAngleRad = 351.0 * .pi / 180.0
        let dotX = cos(stopAngleRad) * dialRadius
        let dotY = sin(stopAngleRad) * dialRadius

        ZStack {
            RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [baseNavy, deepNavy],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                        .stroke(blueEnd.opacity(0.35), lineWidth: max(1, size * 0.03))
                )

            // 270-degree dial track
            Circle()
                .trim(from: 0, to: 0.75)
                .stroke(
                    Color.white.opacity(0.14),
                    style: StrokeStyle(lineWidth: strokeWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(135))
                .frame(width: size * 0.66, height: size * 0.66)

            // Active arc stopping at 80% of the 270-deg dial (0.75 * 0.80 = 0.60)
            Circle()
                .trim(from: 0, to: 0.60)
                .stroke(
                    AngularGradient(
                        gradient: Gradient(colors: [blueStart, blueEnd]),
                        center: .center,
                        startAngle: .degrees(0),
                        endAngle: .degrees(216)
                    ),
                    style: StrokeStyle(lineWidth: strokeWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(135))
                .frame(width: size * 0.66, height: size * 0.66)

            // White stop dot at 80%
            Circle()
                .fill(stopWhite)
                .frame(width: max(2.2, strokeWidth * 1.15), height: max(2.2, strokeWidth * 1.15))
                .shadow(color: blueEnd.opacity(0.75), radius: max(1, size * 0.05))
                .offset(x: dotX, y: dotY)

            // Crisp geometric V monogram core
            PrecisionVShape()
                .fill(stopWhite)
                .frame(width: size * 0.34, height: size * 0.30)
                .offset(y: size * 0.02)
        }
        .frame(width: size, height: size)
        .rotation3DEffect(.degrees(reduceMotion ? 0 : tiltX), axis: (x: 1, y: 0, z: 0), perspective: 0.6)
        .rotation3DEffect(.degrees(reduceMotion ? 0 : tiltY), axis: (x: 0, y: 1, z: 0), perspective: 0.6)
        .onTapGesture {
            guard !reduceMotion else { return }
            withAnimation(.spring(response: 0.32, dampingFraction: 0.68)) {
                tiltY = (tiltY == 0 ? 7 : 0)
                tiltX = (tiltX == 0 ? -4 : 0)
            }
        }
        .accessibilityHidden(true)
    }
}

private struct PrecisionVShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height
        path.move(to: CGPoint(x: 0, y: 0))
        path.addLine(to: CGPoint(x: w * 0.24, y: 0))
        path.addLine(to: CGPoint(x: w * 0.50, y: h * 0.68))
        path.addLine(to: CGPoint(x: w * 0.76, y: 0))
        path.addLine(to: CGPoint(x: w, y: 0))
        path.addLine(to: CGPoint(x: w * 0.59, y: h))
        path.addLine(to: CGPoint(x: w * 0.41, y: h))
        path.closeSubpath()
        return path
    }
}
