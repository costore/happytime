import SwiftUI

/// The foreground drifts up at the sides so the timer face stays clear on short screens.
private struct CloudBank: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.width * x, y: rect.height * y)
        }
        path.move(to: point(0, 0.12))
        path.addCurve(to: point(0.17, 0.46), control1: point(0.08, 0.06), control2: point(0.14, 0.21))
        path.addCurve(to: point(0.36, 0.69), control1: point(0.23, 0.32), control2: point(0.31, 0.41))
        path.addCurve(to: point(0.63, 0.72), control1: point(0.45, 0.51), control2: point(0.55, 0.49))
        path.addCurve(to: point(0.80, 0.51), control1: point(0.67, 0.51), control2: point(0.74, 0.41))
        path.addCurve(to: point(1, 0.16), control1: point(0.84, 0.19), control2: point(0.92, 0.06))
        path.addLine(to: point(1, 1.1))
        path.addLine(to: point(0, 1.1))
        path.closeSubpath()
        return path
    }
}

private struct Cloud: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 20, y: 46))
        path.addCurve(to: CGPoint(x: 22, y: 16), control1: CGPoint(x: -2, y: 46), control2: CGPoint(x: 0, y: 15))
        path.addCurve(to: CGPoint(x: 64, y: 12), control1: CGPoint(x: 30, y: -5), control2: CGPoint(x: 55, y: -5))
        path.addCurve(to: CGPoint(x: 86, y: 22), control1: CGPoint(x: 75, y: 7), control2: CGPoint(x: 84, y: 13))
        path.addCurve(to: CGPoint(x: 85, y: 46), control1: CGPoint(x: 103, y: 23), control2: CGPoint(x: 101, y: 46))
        path.closeSubpath()
        return path.applying(.init(scaleX: rect.width / 100, y: rect.height / 46))
    }
}

struct SkyScene: View {
    enum Mood {
        case ready, counting, asleep

        var sky: [Color] {
            if self == .asleep {
                return [Color(red: 0.70, green: 0.81, blue: 1),
                        Color(red: 0.81, green: 0.84, blue: 1),
                        Color(red: 1, green: 0.90, blue: 0.97)]
            }
            return [Color(red: 0.40, green: 0.78, blue: 1),
                    Color(red: 0.58, green: 0.87, blue: 1),
                    Color(red: 0.89, green: 0.97, blue: 1)]
        }

        var art: String {
            switch self {
            case .ready: "Sunny"
            case .counting: "Wink"
            case .asleep: "Sleepy"
            }
        }
    }

    let mood: Mood
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hovering = false

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            let h = proxy.size.height
            let size = min(w * 0.56, h * 0.97)
            ZStack {
                RadialGradient(colors: [.white.opacity(0.70), .clear],
                               center: UnitPoint(x: 0.5, y: 0.55),
                               startRadius: size * 0.28, endRadius: size * 0.55)
                cloud(width: w * 0.27).position(x: w * 0.065, y: h * 0.40)
                cloud(width: w * 0.19).position(x: w * 0.90, y: h * 0.23)
                sparkle(20).position(x: w * 0.24, y: h * 0.22)
                sparkle(10).position(x: w * 0.28, y: h * 0.12)
                sparkle(13).position(x: w * 0.17, y: h * 0.59)
                sparkle(22).position(x: w * 0.81, y: h * 0.46)
                sparkle(11).position(x: w * 0.87, y: h * 0.53)
                if mood == .asleep {
                    Image(systemName: "zzz")
                        .font(.system(size: 26, weight: .heavy, design: .rounded))
                        .foregroundStyle(Palette.lilac)
                        .rotationEffect(.degrees(10))
                        .position(x: w / 2 + size * 0.42, y: h * 0.10)
                }
                CloudBank()
                    .fill(.white.opacity(0.54))
                    .frame(width: w * 1.19, height: h * 0.52)
                    .position(x: w * 0.54, y: h * 0.75)
                Image(mood.art)
                    .resizable().scaledToFit()
                    .frame(width: size, height: size)
                    .shadow(color: Palette.ink.opacity(0.14), radius: 9, y: 8)
                    .rotationEffect(.degrees(mood == .asleep ? 6 : -6))
                    .offset(y: hovering ? -3 : 2)
                    .position(x: w * 0.5, y: h * 0.49)
                CloudBank()
                    .fill(.white)
                    .frame(width: w, height: h * 0.39)
                    .position(x: w / 2, y: h * 0.805)
            }
            .frame(width: w, height: h)
            .clipped()
        }
        .accessibilityHidden(true)
        .task(id: reduceMotion) {
            if reduceMotion {
                hovering = false
            } else {
                withAnimation(.easeInOut(duration: 3).repeatForever(autoreverses: true)) {
                    hovering = true
                }
            }
        }
    }

    private func cloud(width: CGFloat) -> some View {
        Cloud()
            .fill(LinearGradient(colors: [.white, .white.opacity(0.58)], startPoint: .top, endPoint: .bottom))
            .frame(width: width, height: width * 0.46)
            .shadow(color: Palette.blue.opacity(0.07), radius: 4, y: 4)
    }

    private func sparkle(_ size: CGFloat) -> some View {
        Image(systemName: "sparkle")
            .font(.system(size: size, weight: .bold))
            .foregroundStyle(mood == .asleep ? Palette.honey : .white)
    }
}
