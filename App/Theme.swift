import SwiftUI

enum Palette {
    static let ink = Color(uiColor: BrandColors.ink)
    static let secondary = Color(red: 0.30, green: 0.39, blue: 0.52)
    static let softBlue = Color(red: 0.934, green: 0.962, blue: 1)
    static let line = Color(red: 0.85, green: 0.90, blue: 0.96)
    static let yellow = Color(uiColor: BrandColors.sun)
    static let honey = Color(red: 1, green: 0.77, blue: 0.13)
    static let blue = Color(red: 0.09, green: 0.40, blue: 0.77)
    static let amber = Color(red: 0.78, green: 0.35, blue: 0.025)
    static let red = Color(red: 0.73, green: 0.16, blue: 0.17)
    static let lilac = Color(red: 0.37, green: 0.33, blue: 0.75)
    static let paleLilac = Color(red: 0.92, green: 0.92, blue: 1)
    static let panel = LinearGradient(colors: [Color(red: 0.90, green: 0.96, blue: 1), .white],
                                      startPoint: .top, endPoint: .bottom)
    static let gold = LinearGradient(colors: [Color(red: 1, green: 0.90, blue: 0.39), honey],
                                     startPoint: .top, endPoint: .bottom)
}

struct ResponsivePress: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.967 : 1)
            .opacity(configuration.isPressed ? 0.78 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct PrimaryButton: View {
    enum Style { case navy, sunny, secondary }
    let title: String
    var icon: String?
    var style: Style = .navy
    var disabled = false
    let action: () -> Void

    private var fill: LinearGradient {
        switch style {
        case .navy:
            LinearGradient(colors: [Color(red: 0.15, green: 0.27, blue: 0.46), Palette.ink],
                           startPoint: .top, endPoint: .bottom)
        case .sunny:
            Palette.gold
        case .secondary:
            LinearGradient(colors: [Palette.softBlue], startPoint: .top, endPoint: .bottom)
        }
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 19, weight: .bold))
                        .foregroundStyle(style == .navy ? Palette.yellow : Palette.ink)
                        .accessibilityHidden(true)
                }
                Text(title)
                    .font(.system(style == .secondary ? .headline : .title3, design: .rounded, weight: .bold))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(style == .navy ? .white : Palette.ink)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: style == .secondary ? 58 : 64)
            .background {
                let shape = RoundedRectangle(cornerRadius: 32, style: .continuous)
                shape.fill(fill)
                    .shadow(color: style == .sunny ? .orange.opacity(0.26) : Palette.ink.opacity(0.18),
                            radius: style == .secondary ? 0 : 9, y: style == .secondary ? 0 : 5)
            }
            .contentShape(Rectangle())
        }
        .disabled(disabled)
        .opacity(disabled ? 0.48 : 1)
        .buttonStyle(ResponsivePress())
    }
}

/// The same selection cue is used for time, scope and device choices.
struct ChoiceSurface: View {
    let selected: Bool
    var radius: CGFloat = 24
    var fill: Color = Palette.softBlue

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        ZStack {
            shape.fill(selected ? Color.orange.opacity(0.8) : Palette.line)
                .offset(y: 3)
            if selected {
                shape.fill(Palette.gold)
                    .overlay { shape.strokeBorder(.orange.opacity(0.52), lineWidth: 1.5) }
            } else {
                shape.fill(fill)
                    .overlay { shape.strokeBorder(Palette.line.opacity(0.65)) }
            }
        }
        .accessibilityHidden(true)
    }
}

struct SelectionMark: View {
    var body: some View {
        Image(systemName: "checkmark.circle.fill")
            .font(.system(size: 19, weight: .bold))
            .symbolRenderingMode(.palette)
            .foregroundStyle(Palette.ink, .white)
            .padding(9)
            .accessibilityHidden(true)
    }
}

extension View {
    func panelAction() -> some View {
        padding(.horizontal, 22)
            .padding(.top, 12)
            .padding(.bottom, 18)
    }

    func menuSurface() -> some View {
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        return background(.white)
            .clipShape(shape)
            .overlay { shape.strokeBorder(Palette.line, lineWidth: 1.25).allowsHitTesting(false) }
            .shadow(color: Palette.ink.opacity(0.045), radius: 6, y: 3)
    }
}

struct MenuButton: View {
    let title: String
    let icon: String
    let accent: Color
    var detail: String = ""
    var stacked = false
    var selected = false
    let action: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let twoLines = stacked || typeSize >= .xxLarge
        let layout = twoLines
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(spacing: 8))
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: stacked ? 23 : 19, weight: .semibold))
                    .foregroundStyle(accent)
                    .frame(width: stacked ? 48 : 38, height: stacked ? 48 : 38)
                    .background(accent.opacity(0.11), in: RoundedRectangle(cornerRadius: stacked ? 16 : 13))
                    .accessibilityHidden(true)
                layout {
                    Text(title)
                        .font(.system(stacked ? .title3 : .headline, design: .rounded, weight: .bold))
                    if !twoLines { Spacer(minLength: 0) }
                    if !detail.isEmpty {
                        Text(detail)
                            .font(.system(.callout, design: .rounded, weight: selected ? .bold : .medium))
                            .foregroundStyle(selected ? Palette.ink : Palette.secondary)
                    }
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Palette.secondary)
                    .accessibilityHidden(true)
            }
            .foregroundStyle(Palette.ink)
            .padding(.horizontal, 16)
            .padding(.vertical, stacked ? 14 : 10)
            .frame(maxWidth: .infinity, minHeight: stacked ? 84 : 64)
            .background(selected ? Palette.yellow.opacity(0.34) : .clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(ResponsivePress())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct PanelHeader: View {
    let title: String
    var back = false
    let onClose: () -> Void

    var body: some View {
        ZStack {
            if !title.isEmpty {
                Text(title)
                    .font(.system(.title2, design: .rounded, weight: .bold))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 54)
                    .accessibilityAddTraits(.isHeader)
            }
            HStack {
                if !back { Spacer() }
                Button(action: onClose) {
                    Image(systemName: back ? "chevron.left" : "xmark")
                        .font(.system(size: 18, weight: .bold))
                        .frame(width: 48, height: 48)
                        .background(.white, in: Circle())
                        .shadow(color: Palette.ink.opacity(0.1), radius: 5, y: 2)
                        .contentShape(Rectangle())
                }
                .buttonStyle(ResponsivePress())
                .accessibilityLabel(back ? localized("返回") : localized("关闭"))
                .accessibilityIdentifier("cancel")
                if back { Spacer() }
            }
        }
        .foregroundStyle(Palette.ink)
        .padding(.horizontal, 18)
        .padding(.top, 16)
        .padding(.bottom, 8)
    }
}

/// Keep short forms centered and allow long or enlarged text to scroll independently of the actions.
struct PanelScroll<Content: View>: View {
    @ViewBuilder let content: (CGFloat) -> Content
    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                content(proxy.size.height)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 12)
                    .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }
}

struct ReminderBanner: View {
    @ObservedObject var reminder: FiveMinuteReminder
    var topInset: CGFloat = 10
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            if reminder.visible {
                banner.transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.22), value: reminder.visible)
    }

    private var banner: some View {
        HStack(spacing: 12) {
            Image(systemName: "bell.badge.fill")
                .font(.title2.bold())
                .accessibilityHidden(true)
            Text("只有5分钟了。")
                .font(.system(.title3, design: .rounded, weight: .bold))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button(action: reminder.dismiss) {
                Image(systemName: "xmark")
                    .font(.system(size: 18, weight: .bold))
                    .frame(width: 48, height: 48)
                    .background(.white.opacity(0.68), in: Circle())
                    .contentShape(Rectangle())
            }
            .buttonStyle(ResponsivePress())
            .accessibilityLabel("关闭")
            .accessibilityIdentifier("dismissReminder")
        }
        .foregroundStyle(Palette.ink)
        .padding(.leading, 20)
        .padding([.trailing, .vertical], 10)
        .background(Palette.gold, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .shadow(color: Palette.ink.opacity(0.2), radius: 14, y: 6)
        .padding(.horizontal, 16)
        .padding(.top, topInset)
    }
}
