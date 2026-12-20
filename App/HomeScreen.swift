import Combine
import SwiftUI

struct HomeScreen: View {
    @ObservedObject var model: TimerModel
    @Binding var language: AppLanguage
    @Environment(\.scenePhase) private var phase
    private let ticks = Timer.publish(every: 0.25, on: .main, in: .common).autoconnect()

    private var mood: SkyScene.Mood {
        if model.locked { return .asleep }
        return model.record.session == nil ? .ready : .counting
    }

    var body: some View {
        GeometryReader { geometry in
            let h = geometry.size.height
            let compact = h < 700
            let readyHeight = h * (compact ? 0.21 : 0.26)
            let activeHeight = h * (compact ? 0.30 : 0.35)
            let sky = min(mood == .ready ? readyHeight : activeHeight, 330)
            ZStack(alignment: .top) {
                VStack(spacing: 0) {
                    mood.sky[0].frame(height: geometry.safeAreaInsets.top + 1)
                    Color.white
                }
                .ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 0) {
                        VStack(spacing: 0) {
                            header.frame(height: compact ? 54 : 60)
                            SkyScene(mood: mood).frame(height: sky)
                        }
                        .background {
                            LinearGradient(colors: mood.sky, startPoint: .top, endPoint: .bottom)
                                .ignoresSafeArea(edges: .top)
                        }
                        if model.storageError {
                            ContentUnavailableView {
                                Label("无法读取计时状态", systemImage: "lock.trianglebadge.exclamationmark")
                            } description: {
                                Text("请解锁设备并检查应用的共享存储权限。")
                            } actions: {
                                PrimaryButton(title: localized("重试"), icon: "arrow.clockwise") { model.restore() }
                            }
                        } else if let session = model.record.session {
                            if model.locked { expired }
                            else { countdown(session) }
                        } else {
                            chooseTime(height: h, compact: compact)
                        }
                    }
                    .padding(.bottom, model.record.session == nil ? 4 : (compact ? 14 : 16))
                    .frame(minHeight: h, alignment: .top)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        .foregroundStyle(Palette.ink)
        .onReceive(ticks) { _ in
            if phase == .active { model.tick() }
        }
        .sensoryFeedback(.warning, trigger: model.locked) { _, isLocked in isLocked }
        .overlay(alignment: .top) {
            if model.panel == nil { ReminderBanner(reminder: model.reminder, topInset: 2) }
        }
        .sheet(item: $model.panel) { panel in
            Group {
                switch panel {
                case .custom:
                    CustomDuration(minutes: model.minutes) { model.minutes = $0 }
                case .viewApps:
                    TimedAppsView(model: model)
                case .start, .settings, .manage, .chooseApps:
                    ParentView(model: model, intent: panel)
                }
            }
            .overlay(alignment: .top) { ReminderBanner(reminder: model.reminder) }
        }
    }

    private var header: some View {
        ZStack {
            Group {
                if language == .chinese {
                    HStack(spacing: 4) {
                        Text(verbatim: "再玩")
                        Text(verbatim: "亿")
                            .frame(width: 39, height: 39)
                            .background(Palette.gold, in: RoundedRectangle(cornerRadius: 12))
                            .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(.white.opacity(0.85), lineWidth: 2) }
                            .shadow(color: Palette.amber.opacity(0.25), radius: 2, y: 2)
                            .rotationEffect(.degrees(-8))
                        Text(verbatim: "分钟")
                    }
                    .font(.system(size: 28, weight: .heavy, design: .rounded))
                    .tracking(1)
                } else {
                    Text("再玩亿分钟")
                        .font(.system(size: 25, weight: .heavy, design: .rounded))
                        .tracking(-0.6)
                }
            }
            .lineLimit(1).minimumScaleFactor(0.74)
            .padding(.horizontal, 54)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("再玩亿分钟")
            .accessibilityAddTraits([.isHeader, .isStaticText])
            HStack {
                Button { language = language.other } label: {
                    Text(verbatim: language == .chinese ? "EN" : "中文")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .headerControl()
                }
                .accessibilityLabel(language == .chinese ? "Switch to English" : "切换为中文")
                .accessibilityIdentifier("language")
                Spacer()
                if model.record.session == nil {
                    Button { model.panel = .settings } label: {
                        Image(systemName: "gearshape.fill")
                            .font(.system(size: 24, weight: .medium))
                            .headerControl()
                    }
                    .accessibilityLabel("家长设置")
                    .accessibilityIdentifier("settings")
                }
            }
            .buttonStyle(ResponsivePress())
        }
        .padding(.horizontal, 20)
    }

    private func chooseTime(height: CGFloat, compact: Bool) -> some View {
        VStack(spacing: 0) {
            Text("允许使用时间")
                .font(.system(.title3, design: .rounded, weight: .bold))
                .accessibilityAddTraits(.isHeader)
                .padding(.top, compact ? 0 : 4)
                .padding(.bottom, compact ? 12 : 16)
            DurationPicker(minutes: $model.minutes, tileHeight: min(97, max(68, height * 0.11)),
                           selection: model.record.selection, limitsID: "timedApps",
                           custom: { model.panel = .custom }, editLimits: { model.panel = .chooseApps })
            Spacer(minLength: compact ? 14 : 20)
            PrimaryButton(title: localized("开始计时"), icon: "play.fill") { model.panel = .start }
                .accessibilityIdentifier("start")
            AppInfoButton().padding(.top, 2)
        }
        .padding(.horizontal, 22)
    }

    private func countdown(_ session: PlaySession) -> some View {
        let left = model.remaining
        return VStack(spacing: 0) {
            Spacer(minLength: 8)
            Text("剩余时间").font(.title3.bold())
            Text(model.remainingTime)
                .font(.system(size: 80, weight: .bold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1).minimumScaleFactor(0.52)
                .contentTransition(.numericText(countsDown: true))
                .accessibilityIdentifier("countdown")
                .padding(.vertical, 4)
            TimeTrack(fraction: Double(left) / Double(session.minutes * 60))
                .padding(.horizontal, 15)
                .padding(.vertical, 12)
            Label {
                Text(FamilyCopy.endTime(session.monitorWindow.end))
            } icon: { Image(systemName: "clock.fill") }
                .font(.system(.body, design: .rounded, weight: .semibold).monospacedDigit())
                .foregroundStyle(Palette.secondary)
                .padding(.top, 9)
            authorizationNotice
            Spacer(minLength: 20)
            TimedAppsRow(selection: model.record.selection) { model.panel = .viewApps }
                .menuSurface()
                .accessibilityIdentifier("viewApps")
                .padding(.bottom, 16)
            PrimaryButton(title: localized("家长管理"), icon: "lock.fill") { model.panel = .manage }
                .accessibilityIdentifier("manage")
        }
        .padding(.horizontal, 22)
    }

    @ViewBuilder private var authorizationNotice: some View {
        if !TimerModel.approved {
            Text("屏幕使用时间授权已关闭，无法限制其他应用。请家长在「限时范围」中重新授权。")
                .foregroundStyle(Palette.red)
                .font(.callout)
                .multilineTextAlignment(.center)
                .padding(.top, 12)
        } else if model.monitoringIssue {
            VStack(spacing: 10) {
                Text("系统未能恢复全部计时监控，后台限制可能延迟。")
                    .foregroundStyle(Palette.red)
                PrimaryButton(title: localized("重新检查"), icon: "arrow.clockwise", style: .secondary) { model.restore() }
            }
            .font(.callout)
            .multilineTextAlignment(.center)
            .padding(.top, 12)
        }
    }

    private var expired: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 8)
            Image(systemName: "lock.fill")
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(Palette.lilac)
                .frame(width: 54, height: 54)
                .background(Palette.paleLilac, in: Circle())
                .accessibilityHidden(true)
            Text(FamilyCopy.title)
                .font(.system(.title, design: .rounded, weight: .bold))
                .minimumScaleFactor(0.86)
                .padding(.top, 16)
                .accessibilityAddTraits(.isHeader)
            Text(FamilyCopy.message.replacingOccurrences(of: "，", with: "，\n"))
                .accessibilityLabel(FamilyCopy.message)
                .font(.system(.body, design: .rounded, weight: .medium))
                .foregroundStyle(Color(uiColor: BrandColors.lockMessage))
                .lineSpacing(6)
                .frame(maxWidth: 310)
                .padding(.top, 14)
            authorizationNotice
            Spacer(minLength: 28)
            TimedAppsRow(selection: model.record.selection, expired: true) { model.panel = .viewApps }
                .menuSurface()
                .accessibilityIdentifier("viewApps")
                .padding(.bottom, 16)
            PrimaryButton(title: FamilyCopy.summon, style: .sunny) { model.panel = .manage }
                .accessibilityIdentifier("summon")
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 22)
    }
}

private extension View {
    func headerControl() -> some View {
        frame(width: 48, height: 48)
            .background(.white.opacity(0.80), in: Circle())
            .overlay { Circle().strokeBorder(.white.opacity(0.8), lineWidth: 1.25) }
            .shadow(color: Palette.blue.opacity(0.10), radius: 4, y: 3)
            .contentShape(Rectangle())
    }
}

private struct TimeTrack: View {
    let fraction: Double

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            ZStack(alignment: .leading) {
                Capsule().fill(Palette.softBlue).frame(height: 10)
                Capsule()
                    .fill(LinearGradient(colors: [Palette.yellow, .orange], startPoint: .leading, endPoint: .trailing))
                    .frame(width: width * fraction, height: 10)
                Circle()
                    .fill(.orange)
                    .frame(width: 18, height: 18)
                    .overlay { Circle().strokeBorder(.white, lineWidth: 3) }
                    .shadow(color: .orange.opacity(0.25), radius: 3, y: 1)
                    .offset(x: (width - 18) * fraction)
            }
            .frame(height: proxy.size.height)
        }
        .frame(height: 18)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("剩余时间占比")
        .accessibilityValue(fraction.formatted(.percent.precision(.fractionLength(0))))
    }
}
