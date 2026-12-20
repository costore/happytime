import FamilyControls
import SwiftUI

struct ParentView: View {
    private enum Stage { case gate, panel, change, access }
    @ObservedObject var model: TimerModel
    let intent: TimerModel.Panel
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var stage: Stage = .gate
    @State private var minutes: Int
    @State private var selection: TimedApps
    @State private var custom = false
    @State private var issue: String?
    @State private var changed = false

    init(model: TimerModel, intent: TimerModel.Panel) {
        self.model = model
        self.intent = intent
        _minutes = State(initialValue: model.minutes)
        _selection = State(initialValue: model.record.selection ?? TimedApps())
    }

    private var heading: String {
        switch stage {
        case .gate: return ""
        case .change: return localized("修改家长密码")
        case .access: return intent == .start ? localized("计时 \(minutes) 分钟") : localized("限时范围")
        case .panel: return intent == .settings ? localized("家长设置") : localized("家长管理")
        }
    }

    private var canGoBack: Bool {
        stage == .change || (stage == .access && intent != .start && intent != .chooseApps)
    }

    var body: some View {
        VStack(spacing: 0) {
            PanelHeader(title: heading, back: canGoBack) {
                if canGoBack {
                    selection = model.record.selection ?? TimedApps()
                    stage = .panel
                } else {
                    model.panel = nil
                }
            }
            switch stage {
            case .gate, .change:
                PanelScroll { height in
                    PINPad(changing: stage == .change, mustExist: model.record.session != nil, compact: height < 600) {
                        if stage == .change {
                            changed = true
                            stage = .panel
                        } else if intent == .start || intent == .chooseApps {
                            stage = .access
                        } else {
                            stage = .panel
                        }
                    }
                }
                .id(stage)
            case .panel:
                if intent == .settings { settings }
                else { management }
            case .access:
                AccessPicker(selection: $selection, starting: intent == .start) {
                    if intent == .start { start() }
                    else {
                        perform {
                            try model.saveSelection(selection)
                            if intent == .chooseApps { model.panel = nil }
                            else { stage = .panel }
                        }
                    }
                }
            }
        }
        .foregroundStyle(Palette.ink)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Palette.panel)
        .sheet(isPresented: $custom) {
            CustomDuration(minutes: minutes) { minutes = $0 }
                .overlay(alignment: .top) { ReminderBanner(reminder: model.reminder) }
        }
        .alert("操作未完成", isPresented: Binding(get: { issue != nil }, set: { if !$0 { issue = nil } })) {
            Button("知道了") {
                if stage == .gate { model.panel = nil }
            }
        } message: { Text(issue ?? "") }
    }

    private var settings: some View {
        VStack(spacing: 0) {
            PanelScroll { height in
                VStack(spacing: 16) {
                    if !typeSize.isAccessibilitySize {
                        Image("Sunny")
                            .resizable().scaledToFit().frame(height: height < 540 ? 110 : 144)
                            .rotationEffect(.degrees(-8))
                            .overlay(alignment: .bottomTrailing) {
                                Image(systemName: "checkmark.shield.fill")
                                    .font(.system(size: 29, weight: .semibold))
                                    .foregroundStyle(Palette.blue)
                                    .frame(width: 52, height: 52)
                                    .background(.white, in: Circle())
                                    .shadow(color: Palette.blue.opacity(0.14), radius: 6, y: 3)
                            }
                            .accessibilityHidden(true)
                            .padding(.bottom, 10)
                    }
                    TimedAppsRow(selection: selection, stacked: true) { stage = .access }
                        .menuSurface()
                        .accessibilityIdentifier("editApps")
                    MenuButton(title: localized("修改家长密码"), icon: "key.fill", accent: Palette.lilac,
                               detail: changed ? localized("已修改") : localized("调整限时或解锁时使用"),
                               stacked: true) {
                        changed = false
                        stage = .change
                    }
                    .menuSurface()
                    .accessibilityIdentifier("changePIN")
                    Label {
                        Text("锁屏或关机都不暂停计时。重启后首次解锁需要 iPhone 锁屏密码，请勿告诉孩子。")
                            .font(.subheadline)
                            .lineSpacing(4)
                    } icon: {
                        Image(systemName: "info.circle.fill")
                    }
                    .foregroundStyle(Palette.secondary)
                    .padding(.horizontal, 4)
                    .padding(.top, 4)
                    AppInfoButton()
                }
            }
            PrimaryButton(title: localized("完成"), icon: "checkmark") { model.panel = nil }
                .accessibilityIdentifier("settingsDone")
                .panelAction()
        }
    }

    private var management: some View {
        VStack(spacing: 0) {
            PanelScroll { height in
                let compact = height < 495
                VStack(spacing: compact ? 14 : 22) {
                    VStack(spacing: 10) {
                        if !compact && model.locked {
                            Image("Sleepy")
                                .resizable().scaledToFit().frame(height: 84)
                                .accessibilityHidden(true)
                        } else if !compact {
                            Text("剩余时间").font(.headline)
                            Text(model.remainingTime)
                                .font(.system(size: 44, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .lineLimit(1).minimumScaleFactor(0.75)
                                .contentTransition(.numericText(countsDown: true))
                        }
                        Text(model.locked ? localized("已到时，可重新计时或解除限制") : localized("重新计时后，将从所选时长重新倒数"))
                            .font(.callout.weight(.medium))
                            .multilineTextAlignment(.center)
                            .foregroundStyle(Palette.secondary)
                    }
                    DurationPicker(minutes: $minutes, tileHeight: compact ? 72 : 80, selection: selection, limitsID: "editApps",
                                   custom: { custom = true }, editLimits: { stage = .access })
                }
            }
            VStack(spacing: 14) {
                PrimaryButton(title: localized("重新计时"), icon: "arrow.clockwise", action: start)
                    .accessibilityIdentifier("restart")
                PrimaryButton(title: model.locked ? localized("解除限制") : localized("结束计时并解除限制"),
                              icon: "lock.open.fill", style: .secondary) {
                    perform { try model.unlock() }
                }
                .accessibilityIdentifier("unlock")
            }
            .panelAction()
        }
    }

    private func start() {
        if TimerModel.canStart(with: selection) {
            perform { try model.start(minutes: minutes, selection: selection) }
        } else {
            stage = .access
        }
    }

    private func perform(_ operation: () throws -> Void) {
        do { try operation() }
        catch let problem as TimerModel.TimerIssue { issue = problem.errorDescription }
        catch { issue = localized("无法保存计时设置，请检查共享存储权限和设备剩余空间。") }
    }
}
