import SwiftUI

enum Palette {
    static let ink = Color(uiColor: BrandColors.ink)
    static let secondary = Color(red: 0.34, green: 0.42, blue: 0.54)
    static let softBlue = Color(red: 0.943, green: 0.966, blue: 0.99)
    static let line = Color(red: 0.87, green: 0.907, blue: 0.952)
    static let yellow = Color(uiColor: BrandColors.sun)
    static let red = Color(red: 0.76, green: 0.18, blue: 0.17)
    static let day = [Color(red: 0.48, green: 0.81, blue: 1), Color(red: 0.86, green: 0.95, blue: 1)]
    static let restingSky = [Color(red: 0.66, green: 0.87, blue: 1),
                             Color(red: 0.81, green: 0.87, blue: 1),
                             Color(red: 0.98, green: 0.89, blue: 0.98)]
    static let lilac = Color(red: 0.37, green: 0.33, blue: 0.75)
    static let paleLilac = Color(red: 0.92, green: 0.92, blue: 1)
}

struct ResponsivePress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.967 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct PrimaryButton: View {
    enum Style { case navy, sunny }
    let title: String
    var icon: String?
    var style: Style = .navy
    var disabled = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if let icon { Image(systemName: icon).font(.system(size: 17, weight: .bold)) }
                Text(title).font(.system(.title3, design: .rounded, weight: .bold))
            }
            .foregroundStyle(style == .sunny ? Palette.ink : .white)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 62)
            .background {
                Capsule()
                    .fill(style == .sunny ? Palette.yellow : Palette.ink)
                    .shadow(color: style == .sunny ? .orange.opacity(0.21) : Palette.ink.opacity(0.17),
                            radius: 9, y: 5)
            }
            .contentShape(Capsule())
        }
        .disabled(disabled)
        .opacity(disabled ? 0.45 : 1)
        .buttonStyle(ResponsivePress())
    }
}

struct PanelHeader: View {
    let title: String
    let onClose: () -> Void

    var body: some View {
        ZStack(alignment: .trailing) {
            Text(title).font(.headline.bold())
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 40)
            Button(action: onClose) {
                Image(systemName: "xmark").font(.system(size: 14, weight: .bold))
                    .frame(width: 33, height: 33)
                    .background(Palette.softBlue, in: Circle())
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("关闭")
            .accessibilityIdentifier("cancel")
        }
        .foregroundStyle(Palette.ink)
        .padding(.horizontal, 16)
        .padding(.top, 14)
    }
}

/// The top edge of the white content area is a single continuous cloud bank.
private struct CloudBank: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let w = rect.width, h = rect.height
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: w * x, y: h * y) }
        p.move(to: point(0, 0.19))
        p.addCurve(to: point(0.22, 0.53), control1: point(0.09, 0.08), control2: point(0.17, 0.21))
        p.addCurve(to: point(0.43, 0.62), control1: point(0.3, 0.37), control2: point(0.39, 0.44))
        p.addCurve(to: point(0.70, 0.53), control1: point(0.5, 0.39), control2: point(0.62, 0.29))
        p.addCurve(to: point(0.855, 0.35), control1: point(0.74, 0.37), control2: point(0.8, 0.3))
        p.addCurve(to: point(1, 0.06), control1: point(0.89, 0.14), control2: point(0.94, 0.04))
        p.addLine(to: point(1, 1.1))
        p.addLine(to: point(0, 1.1))
        p.closeSubpath()
        return p
    }
}

private struct Puff: View {
    var body: some View {
        ZStack(alignment: .bottom) {
            Capsule().frame(width: 86, height: 22)
            Circle().frame(width: 42).offset(x: -8)
            Circle().frame(width: 30).offset(x: 14)
        }
        .foregroundStyle(.white)
    }
}

struct SkyScene: View {
    enum Mood { case ready, counting, asleep }
    let mood: Mood
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hovering = false

    private var art: String {
        switch mood {
        case .ready: return "Sunny"
        case .counting: return "Wink"
        case .asleep: return "Sleepy"
        }
    }

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            let h = proxy.size.height
            let size = min(w * 0.61, h * 0.99)
            ZStack {
                if mood == .asleep {
                    RadialGradient(colors: [Color(red: 1, green: 0.97, blue: 0.84), .white.opacity(0.66), .clear],
                                   center: UnitPoint(x: 0.5, y: 0.58),
                                   startRadius: size * 0.27, endRadius: size * 0.58)
                }
                Puff().opacity(0.77).scaleEffect(0.88).position(x: w * 0.08, y: h * 0.4)
                Puff().opacity(0.64).scaleEffect(0.66).position(x: w * 0.9, y: h * 0.26)
                Puff().opacity(0.63).scaleEffect(0.95).position(x: w * 0.8, y: h * 0.72)
                jewel(size: 17).position(x: w * 0.24, y: h * 0.22)
                jewel(size: 10).position(x: w * 0.29, y: h * 0.13)
                jewel(size: 19).position(x: w * 0.82, y: h * 0.53)
                jewel(size: 11).position(x: w * 0.17, y: h * 0.66)
                if mood == .asleep {
                    Image(systemName: "zzz")
                        .font(.system(size: 24, weight: .heavy, design: .rounded))
                        .foregroundStyle(Palette.lilac)
                        .rotationEffect(.degrees(12))
                        .position(x: w * 0.74, y: h * 0.13)
                }
                CloudBank()
                    .fill(.white.opacity(0.49))
                    .frame(width: w, height: h * 0.47)
                    .scaleEffect(x: -1, y: 1)
                    .position(x: w / 2, y: h * 0.85)
                Image(art)
                    .resizable().scaledToFit()
                    .frame(width: size, height: size)
                    .rotationEffect(.degrees(hovering ? 1.8 : -1.8))
                    .offset(y: hovering ? -4 : 2)
                    .position(x: w * 0.5, y: h * 0.52)
                CloudBank()
                    .fill(.white)
                    .frame(width: w, height: h * 0.31)
                    .position(x: w / 2, y: h * 0.848)
            }
            .frame(width: w, height: h)
            .clipped()
        }
        .accessibilityHidden(true)
        .task(id: reduceMotion) {
            if reduceMotion { hovering = false }
            else {
                withAnimation(.easeInOut(duration: 3).repeatForever(autoreverses: true)) {
                    hovering = true
                }
            }
        }
    }

    private func jewel(size: CGFloat) -> some View {
        Image(systemName: "sparkle")
            .font(.system(size: size, weight: .semibold))
            .foregroundStyle(mood == .asleep ? Color(red: 1, green: 0.71, blue: 0.12) : .white)
    }
}
