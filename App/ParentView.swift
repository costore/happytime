import FamilyControls
import SwiftUI

struct ParentView: View {
    private enum Stage { case gate, panel, change, access }
    @ObservedObject var model: TimerModel
    let intent: TimerModel.Panel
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

    var body: some View {
        VStack(spacing: 0) {
            PanelHeader(title: heading) {
                if (stage == .access && intent != .start && intent != .chooseApps) || stage == .change {
                    selection = model.record.selection ?? TimedApps()
                    stage = .panel
                } else {
                    model.panel = nil
                }
            }
            GeometryReader { proxy in
                ScrollView {
                    Group {
                        switch stage {
                        case .gate, .change:
                            PINPad(changing: stage == .change, mustExist: model.record.session != nil) {
                                if stage == .change {
                                    changed = true
                                    stage = .panel
                                } else if intent == .start || intent == .chooseApps {
                                    stage = .access
                                } else {
                                    stage = .panel
                                }
                            }
                            .id(stage)
                        case .panel:
                            if intent == .settings { settings }
                            else { management }
                        case .access:
                            AccessPicker(selection: $selection, commitTitle: intent == .start ? localized("开始计时") : localized("保存")) {
                                if intent == .start { start() }
                                else {
                                    perform {
                                        try model.saveSelection(selection)
                                        if intent == .chooseApps { model.panel = nil }
                                        else { stage = .panel }
                                    }
                                }
                            }
                            .padding(.horizontal, 24)
                            .padding(.vertical, 16)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: proxy.size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        .foregroundStyle(Palette.ink)
        .presentationDetents([.height(640), .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(.white)
        .sheet(isPresented: $custom) { CustomDuration { minutes = $0 } }
        .alert("操作未完成", isPresented: Binding(get: { issue != nil }, set: { if !$0 { issue = nil } })) {
            Button("知道了") {
                if stage == .gate { model.panel = nil }
            }
        } message: { Text(issue ?? "") }
    }

    private var settings: some View {
        VStack(spacing: 18) {
            Image("Sunny").resizable().scaledToFit().frame(height: 130)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 14) {
                TimedAppsRow(selection: selection) { stage = .access }
                    .accessibilityIdentifier("editApps")
                settingsRow(localized("修改家长密码"), icon: "key.fill", value: changed ? localized("已修改") : "") {
                    changed = false
                    stage = .change
                }
                .accessibilityIdentifier("changePIN")
                Text("锁屏或关机都不暂停计时。重启后，首次解锁需要 iPhone 锁屏密码，请勿告诉孩子。调整计时、修改范围或解除限制需要单独的家长密码。")
                    .foregroundStyle(Palette.secondary)
                    .font(.footnote)
                    .lineSpacing(4)
            }
            .padding(.top, 10)
            PrimaryButton(title: localized("完成")) { model.panel = nil }
                .padding(.top, 14)
        }
        .padding(24)
    }

    private func settingsRow(_ text: String, icon: String, value: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                Text(text).bold()
                Spacer()
                Text(value).foregroundStyle(Palette.secondary).font(.subheadline)
                Image(systemName: "chevron.right").font(.footnote.bold())
            }
            .padding(18)
            .background(Palette.softBlue, in: RoundedRectangle(cornerRadius: 20))
        }
        .buttonStyle(ResponsivePress())
    }

    private var management: some View {
        VStack(spacing: 17) {
            Text(model.locked ? localized("已到时，可重新计时或解除限制") : localized("重新计时后，将从所选时长重新倒数"))
                .font(.subheadline).foregroundStyle(Palette.secondary)
            DurationGrid(minutes: $minutes, tileHeight: 78) { custom = true }
            TimedAppsRow(selection: selection) { stage = .access }
                .accessibilityIdentifier("editApps")
            PrimaryButton(title: localized("重新计时"), icon: "arrow.clockwise", action: start)
                .accessibilityIdentifier("restart")
            Button { perform { try model.unlock() } } label: {
                Label(model.locked ? localized("解除限制") : localized("结束计时并解除限制"), systemImage: "lock.open")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 46)
            }
            .accessibilityIdentifier("unlock")
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 16)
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
