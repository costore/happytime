import SwiftUI

/// Available before PIN setup. Never offer a route into the browser from a running or expired timer.
struct AppInfoButton: View {
    @State private var showingInfo = false

    var body: some View {
        Button { showingInfo = true } label: {
            HStack(spacing: 7) {
                Image(systemName: "info.circle")
                Text("隐私与支持")
                Image(systemName: "chevron.right").font(.caption.bold())
            }
            .font(.system(.subheadline, design: .rounded, weight: .semibold))
            .foregroundStyle(Palette.secondary)
            .padding(.horizontal, 14)
            .frame(minHeight: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(ResponsivePress())
        .accessibilityIdentifier("appInfo")
        .sheet(isPresented: $showingInfo) { AppInfoSheet() }
    }
}

private struct AppInfoSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    private var version: String {
        let info = Bundle.main.infoDictionary
        let release = info?["CFBundleShortVersionString"] as? String ?? "–"
        let build = info?["CFBundleVersion"] as? String ?? "–"
        return localized("版本 \(release)（\(build)）")
    }

    var body: some View {
        VStack(spacing: 0) {
            PanelHeader(title: localized("隐私与支持")) { dismiss() }
            PanelScroll { height in
                VStack(spacing: 20) {
                    VStack(spacing: 7) {
                        if !typeSize.isAccessibilitySize {
                            Image("Wink")
                                .resizable().scaledToFit().frame(height: height < 570 ? 92 : 140)
                                .accessibilityHidden(true)
                        }
                        Text("再玩亿分钟").font(.system(.title, design: .rounded, weight: .bold))
                        Text(version)
                            .font(.subheadline.weight(.medium).monospacedDigit())
                            .foregroundStyle(Palette.secondary)
                            .accessibilityIdentifier("appVersion")
                    }
                    Text("计时、应用选择和家长密码校验都在本机完成，无需注册账号。")
                        .font(.callout).lineSpacing(4)
                        .foregroundStyle(Palette.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    VStack(spacing: 0) {
                        resource("privacy.html", title: localized("隐私政策"), icon: "hand.raised.fill", color: Palette.blue)
                            .accessibilityIdentifier("privacyPolicy")
                        Rectangle().fill(Palette.line).frame(height: 1).padding(.horizontal, 16)
                        resource("", title: localized("技术支持"), icon: "questionmark.bubble.fill", color: Palette.lilac)
                            .accessibilityIdentifier("support")
                    }
                    .menuSurface()
                    VStack(spacing: 5) {
                        Text("联系邮箱").font(.subheadline).foregroundStyle(Palette.secondary)
                        Text(verbatim: "costore1982@gmail.com")
                            .textSelection(.enabled).font(.body.weight(.semibold))
                    }
                }
                .multilineTextAlignment(.center)
            }
        }
        .foregroundStyle(Palette.ink)
        .presentationDragIndicator(.visible)
        .presentationBackground(Palette.panel)
    }

    private func resource(_ path: String, title: String, icon: String, color: Color) -> some View {
        let anchor = AppLanguage.current == .english ? "#en" : ""
        let url = URL(string: "https://costore.github.io/happytime/\(path)\(anchor)")!
        return Link(destination: url) {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .foregroundStyle(color)
                    .frame(width: 44, height: 44)
                    .background(color.opacity(0.1), in: RoundedRectangle(cornerRadius: 14))
                Text(title).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Image(systemName: "arrow.up.right").foregroundStyle(Palette.secondary)
            }
            .font(.system(.headline, design: .rounded, weight: .bold))
            .foregroundStyle(Palette.ink)
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(ResponsivePress())
        .accessibilityLabel(title)
    }
}
