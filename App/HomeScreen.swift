import Combine
import SwiftUI

struct HomeScreen: View {
    @ObservedObject var model: TimerModel
    @Binding var language: AppLanguage
    @Environment(\.scenePhase) private var phase
    private let ticks = Timer.publish(every: 0.25, on: .main, in: .common).autoconnect()

    var body: some View {
        GeometryReader { geometry in
            let h = geometry.size.height
            let compact = h < 675
            let ready = model.record.session == nil
            let skyColors = model.locked ? Palette.restingSky : Palette.day
            let sky = min(h * (ready ? (compact ? 0.225 : 0.28) : 0.345), 342)
            let headerHeight: CGFloat = compact ? 48 : 58

            ZStack(alignment: .top) {
                VStack(spacing: 0) {
                    skyColors[0]
                        .frame(height: geometry.safeAreaInsets.top + 1)
                    Color.white
                }
                .ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 0) {
                        VStack(spacing: 0) {
                            header.frame(height: headerHeight)
                            SkyScene(mood: model.locked ? .asleep : (ready ? .ready : .counting))
                                .frame(height: sky)
                        }
                        .background {
                            LinearGradient(colors: skyColors,
                                           startPoint: .top, endPoint: .bottom)
                                .ignoresSafeArea(edges: .top)
                        }
                        if model.storageError {
                            ContentUnavailableView {
                                Label("无法读取计时状态", systemImage: "lock.trianglebadge.exclamationmark")
                            } description: {
                                Text("请解锁设备并检查应用的共享存储权限。")
                            } actions: {
                                Button("重试") { model.restore() }
                            }
                        } else if let session = model.record.session {
                            if model.locked { expired }
                            else { countdown(session) }
                        } else {
                            chooseTime(height: h, compact: compact)
                        }
                    }
                    .padding(.bottom, compact ? 12 : 20)
                    .frame(minHeight: h)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        .foregroundStyle(Palette.ink)
        .onReceive(ticks) { _ in
            if phase == .active { model.tick() }
        }
        .sensoryFeedback(.warning, trigger: model.locked) { _, isLocked in isLocked }
        .sheet(item: $model.panel) { panel in
            switch panel {
            case .custom:
                CustomDuration { model.minutes = $0 }
            case .viewApps:
                TimedAppsView(model: model)
            case .start, .settings, .manage, .chooseApps:
                ParentView(model: model, intent: panel)
            }
        }
    }

    private var header: some View {
        ZStack {
            Text("快乐时光")
                .font(.system(size: 27, weight: .heavy, design: .rounded))
                .tracking(language == .chinese ? 1.5 : 0)
                .lineLimit(1).minimumScaleFactor(0.8)
                .padding(.horizontal, 66)
                .accessibilityAddTraits(.isHeader)
            HStack {
                Button { language = language.other } label: {
                    Text(verbatim: language == .chinese ? "EN" : "中文")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .frame(width: 40, height: 40)
                        .background(.white.opacity(0.57), in: Circle())
                        .frame(width: 46, height: 46)
                        .contentShape(Circle())
                }
                .buttonStyle(ResponsivePress())
                .accessibilityLabel(language == .chinese ? "Switch to English" : "切换为中文")
                .accessibilityIdentifier("language")
                Spacer()
            }
            .padding(.horizontal, 19)
            if model.record.session == nil {
                HStack {
                    Spacer()
                    Button { model.panel = .settings } label: {
                        Image(systemName: "gearshape.fill")
                            .font(.system(size: 20, weight: .medium))
                            .frame(width: 40, height: 40)
                            .background(.white.opacity(0.57), in: Circle())
                            .frame(width: 46, height: 46)
                            .contentShape(Circle())
                    }
                    .buttonStyle(ResponsivePress())
                    .accessibilityLabel("家长设置")
                    .accessibilityIdentifier("settings")
                }
                .padding(.horizontal, 19)
            }
        }
    }

    private func chooseTime(height: CGFloat, compact: Bool) -> some View {
        VStack(spacing: 0) {
            Text("允许使用时间")
                .font(.system(.title3, design: .rounded, weight: .bold))
                .padding(.top, compact ? 3 : 8)
                .padding(.bottom, compact ? 11 : 18)
            DurationGrid(minutes: $model.minutes, tileHeight: min(97, max(66, height * 0.111))) {
                model.panel = .custom
            }
            TimedAppsRow(selection: model.record.selection) { model.panel = .chooseApps }
                .accessibilityIdentifier("timedApps")
                .padding(.top, 12)
            Spacer(minLength: compact ? 16 : 23)
            PrimaryButton(title: localized("开始计时"), icon: "play.fill") { model.panel = .start }
                .accessibilityIdentifier("start")
        }
        .padding(.horizontal, 24)
    }

    private func countdown(_ session: PlaySession) -> some View {
        let left = model.remaining
        let clock = left >= 3600
            ? String(format: "%d:%02d:%02d", left / 3600, left / 60 % 60, left % 60)
            : String(format: "%02d:%02d", left / 60, left % 60)
        return VStack(spacing: 0) {
            Spacer(minLength: 12)
            Text("剩余时间").font(.title3.bold())
            Text(clock)
                .font(.system(size: 77, weight: .bold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1).minimumScaleFactor(0.52)
                .contentTransition(.numericText(countsDown: true))
                .accessibilityIdentifier("countdown")
                .padding(.vertical, 8)
            ProgressView(value: Double(left), total: Double(session.minutes * 60))
                .tint(Color.orange)
                .scaleEffect(x: 1, y: 1.75)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .accessibilityLabel("剩余时间占比")
            Label {
                Text(FamilyCopy.endTime(session.monitorWindow.end))
            } icon: { Image(systemName: "clock") }
                .font(.callout.weight(.medium))
                .foregroundStyle(Palette.secondary)
                .padding(.top, 13)
            authorizationNotice
            Spacer(minLength: 24)
            TimedAppsRow(selection: model.record.selection) { model.panel = .viewApps }
                .accessibilityIdentifier("viewApps")
                .padding(.bottom, 16)
            PrimaryButton(title: localized("家长管理"), icon: "lock.fill") { model.panel = .manage }
                .accessibilityIdentifier("manage")
        }
        .padding(.horizontal, 24)
    }

    @ViewBuilder private var authorizationNotice: some View {
        if !TimerModel.approved {
            Text("屏幕使用时间授权已关闭，无法限制其他应用。请家长在「限时范围」中重新授权。")
                .foregroundStyle(Palette.red)
                .font(.footnote)
                .multilineTextAlignment(.center)
                .padding(.top, 12)
        } else if model.monitoringIssue {
            VStack(spacing: 4) {
                Text("系统未能恢复全部计时监控，后台限制可能延迟。")
                    .foregroundStyle(Palette.red)
                Button("重新检查") { model.restore() }
                    .buttonStyle(.bordered)
            }
            .font(.footnote)
            .multilineTextAlignment(.center)
            .padding(.top, 12)
        }
    }

    private var expired: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 10)
            Image(systemName: "lock.fill")
                .font(.system(size: 23, weight: .semibold))
                .foregroundStyle(Palette.lilac)
                .frame(width: 52, height: 52)
                .background(Palette.paleLilac, in: Circle())
                .accessibilityHidden(true)
            Text(FamilyCopy.title)
                .font(.system(.title, design: .rounded, weight: .bold))
                .minimumScaleFactor(0.86)
                .padding(.top, 18)
                .accessibilityAddTraits(.isHeader)
            Text(FamilyCopy.message.replacingOccurrences(of: "，", with: "，\n"))
                .accessibilityLabel(FamilyCopy.message)
                .font(.system(.body, design: .rounded, weight: .medium))
                .foregroundStyle(Color(uiColor: BrandColors.lockMessage))
                .lineSpacing(6)
                .frame(maxWidth: language == .chinese ? 220 : 310)
                .padding(.top, 16)
            authorizationNotice
            Spacer(minLength: 36)
            TimedAppsRow(selection: model.record.selection, expired: true) { model.panel = .viewApps }
                .accessibilityIdentifier("viewApps")
                .padding(.bottom, 16)
            PrimaryButton(title: FamilyCopy.summon, style: .sunny) { model.panel = .manage }
                .accessibilityIdentifier("summon")
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 24)
    }
}
