import FamilyControls
import SwiftUI

private extension TimedApps {
    var summary: String {
        if scope == .wholeDevice { return localized("整机计时") }
        return appCount == 0 ? localized("请选择应用") : localized("已选 \(appCount) 个")
    }
}

struct TimedAppsRow: View {
    let selection: TimedApps?
    var expired = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: (selection?.scope ?? .wholeDevice) == .wholeDevice ? "iphone" : "square.grid.2x2.fill")
                    .font(.system(size: 17, weight: .medium))
                Text(expired && TimerModel.approved ? localized("已锁定范围") : localized("限时范围")).font(.body.weight(.semibold))
                Spacer(minLength: 4)
                Text(selection?.summary ?? localized("整机计时")).font(.subheadline)
                    .foregroundStyle(Palette.secondary)
                    .lineLimit(1).minimumScaleFactor(0.75)
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Palette.secondary)
            }
            .foregroundStyle(Palette.ink)
            .padding(.horizontal, 19)
            .frame(minHeight: 55)
            .background(.white, in: RoundedRectangle(cornerRadius: 19, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 19, style: .continuous)
                    .strokeBorder(Palette.line, lineWidth: 1.5)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(ResponsivePress())
    }
}

/// This screen is reachable only after the parent gate.
struct AccessPicker: View {
    @Binding var selection: TimedApps
    let commitTitle: String
    let onSave: () -> Void
    @AppStorage("authorizedChild") private var authorizedChild = false

    #if !targetEnvironment(simulator)
    @ObservedObject private var center = AuthorizationCenter.shared
    @State private var choosing = false
    @State private var authorizing = false
    @State private var problem = ""
    @State private var childDevice = false
    #endif

    private var whole: Bool { selection.scope == .wholeDevice }

    var body: some View {
        VStack(spacing: whole ? 20 : 12) {
            Picker("限时范围", selection: $selection.scope) {
                Text("整机计时").tag(LimitScope.wholeDevice)
                Text("指定应用").tag(LimitScope.selected)
            }
            .pickerStyle(.segmented)

            if whole {
                Image("Sunny").resizable().scaledToFit().frame(height: 92)
                    .accessibilityHidden(true)
                VStack(spacing: 8) {
                    Text("计时期间，手机照常使用")
                        .font(.headline)
                    Text("到时限制所有可管控的应用和网站。iPhone 不会自动熄屏，部分系统功能仍可用。")
                        .font(.subheadline).foregroundStyle(Palette.secondary)
                        .multilineTextAlignment(.center).lineSpacing(4)
                }
            } else {
                Text("所选应用共用一个倒计时，到时只锁定这些应用。")
                    .font(.subheadline.weight(.medium)).lineSpacing(3)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            #if targetEnvironment(simulator)
            if !whole {
                SampleGrid(selection: selection, editing: true, locked: []) { item in
                    if !selection.samples.insert(item).inserted { selection.samples.remove(item) }
                }
            }
            removalChoice
            Text("模拟器仅演示效果，真机需授权「屏幕使用时间」。")
                .font(.caption).foregroundStyle(Palette.secondary)
            #else
            if !TimerModel.approved {
                authorization
            } else {
                if !whole { appSelection }
                if authorizedChild {
                    Label("已通过家人共享授权，删除「快乐时光」需家长批准。", systemImage: "checkmark.shield.fill")
                        .font(.footnote).foregroundStyle(Palette.secondary)
                } else {
                    removalChoice
                }
            }
            #endif
            if TimerModel.approved {
                PrimaryButton(title: commitTitle, disabled: !selection.isValid, action: onSave)
                    .accessibilityIdentifier("saveApps")
            }
        }
        .onAppear {
            selection.prepareForConfirmation(onChildDevice: authorizedChild)
        }
    }

    private var removalChoice: some View {
        VStack(alignment: .leading, spacing: 5) {
            Toggle(isOn: $selection.preventRemoval) {
                Label("防止卸载", systemImage: "shield.lefthalf.filled")
                    .font(.body.weight(.semibold))
            }
            .tint(.green)
            .accessibilityIdentifier("preventRemoval")
            Text("开启后禁止删除所有 App，直至家长解除限制。机主仍可在系统设置中撤销授权。")
                .font(.caption).foregroundStyle(Palette.secondary).lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .background(Palette.softBlue, in: RoundedRectangle(cornerRadius: 18))
    }

    #if !targetEnvironment(simulator)
    @ViewBuilder private var authorization: some View {
        Picker("设备类型", selection: $childDevice) {
            Text("我的手机").tag(false)
            Text("孩子的手机").tag(true)
        }
        .pickerStyle(.segmented)
        Text(childDevice
             ? localized("适用于「家人共享」里的儿童账户，需家庭中的家长或监护人批准。")
             : localized("适用于把自己的手机暂时交给孩子。机主可以从系统设置撤销授权。"))
            .font(.footnote)
            .foregroundStyle(Palette.secondary)
        PrimaryButton(title: authorizing ? localized("正在请求授权…") : localized("授权屏幕使用时间"), disabled: authorizing) {
            Task { await authorize() }
        }
        if !problem.isEmpty { Text(problem).font(.footnote).foregroundStyle(Palette.red) }
    }

    @ViewBuilder private var appSelection: some View {
        Button { choosing = true } label: {
            HStack {
                Image(systemName: "plus.circle.fill")
                Text("选择应用").bold()
                Spacer()
                Text(selection.summary).foregroundStyle(Palette.secondary).font(.subheadline)
                Image(systemName: "chevron.right")
            }
            .padding(18)
            .background(Palette.softBlue, in: RoundedRectangle(cornerRadius: 20))
        }
        .familyActivityPicker(
            headerText: localized("勾选需要限时的应用，最多 50 个。网站不参与计时。"),
            isPresented: $choosing,
            selection: Binding(get: { selection.activities }, set: { picked in
                selection.activities.applicationTokens = picked.applicationTokens
            })
        )
        if selection.appCount > 50 {
            Text("最多可选 50 个应用，请减少选择。")
                .foregroundStyle(Palette.red).font(.footnote)
        } else if selection.appCount == 0 {
            Text("请至少选择一个要限时的应用。")
                .foregroundStyle(Palette.secondary).font(.footnote)
        } else {
            TokenList(selection: selection)
        }
    }

    @MainActor
    private func authorize() async {
        authorizing = true
        defer { authorizing = false }
        problem = ""
        do {
            try await center.requestAuthorization(for: childDevice ? .child : .individual)
            if TimerModel.approved {
                // Previously issued tokens are invalid after authorization is revoked.
                authorizedChild = childDevice
                selection.activities = FamilyActivitySelection(includeEntireCategory: true)
                selection.prepareForConfirmation(onChildDevice: childDevice)
                choosing = selection.scope == .selected
            } else {
                problem = localized("未获得授权，请检查「设置」中的屏幕使用时间权限。")
            }
        } catch {
            problem = localized("未获得授权。请确认账户类型、屏幕使用时间权限和网络后重试。")
        }
    }
    #endif
}

struct TimedAppsView: View {
    @ObservedObject var model: TimerModel
    #if targetEnvironment(simulator)
    @State private var tried: SampleApp?
    #endif

    var body: some View {
        VStack(spacing: 0) {
            #if targetEnvironment(simulator)
            PanelHeader(title: localized("应用预览")) { model.panel = nil }
            #else
            PanelHeader(title: model.locked && TimerModel.approved ? localized("已锁定范围") : localized("限时范围")) { model.panel = nil }
            #endif
            ScrollView {
                if let selection = model.record.selection {
                    VStack(spacing: 22) {
                        #if targetEnvironment(simulator)
                        let locked = model.record.shieldedApps(at: .now)
                        let whole = selection.scope == .wholeDevice
                        let preview = whole
                            ? (locked.isEmpty ? localized("整机计时中，所有示例应用均可使用。") : localized("整机计时已结束，示例应用均已锁定。"))
                            : (locked.isEmpty ? localized("点一下示例应用，看看哪些正在计时。") : localized("只有到时的应用被锁定。点一下试试。"))
                        Text(preview)
                            .foregroundStyle(Palette.secondary).font(.subheadline)
                        SampleGrid(selection: selection, editing: false, locked: locked) { tried = $0 }
                        if selection.preventRemoval {
                            Label("防卸载已开启（模拟）", systemImage: "shield.lefthalf.filled")
                                .font(.subheadline.weight(.medium))
                        }
                        if let tried {
                            if locked.contains(tried) {
                                Text("\(tried.title)已到时，需家长解锁。")
                                    .font(.headline)
                                Button(FamilyCopy.summon) { model.panel = .manage }
                                    .font(.headline).frame(minHeight: 44)
                            } else if whole {
                                Text("\(tried.title)可用，整机倒计时仍在继续。").font(.headline)
                            } else if selection.samples.contains(tried) {
                                Image(systemName: "timer").font(.title).foregroundStyle(Palette.ink)
                                Text(selection.appCount == 1 ? localized("\(tried.title)可用，正在计时。") :
                                        localized("\(tried.title)可用，与其他限时应用共用倒计时。"))
                                    .font(.headline)
                            } else {
                                Image(systemName: "checkmark.circle.fill").font(.title).foregroundStyle(.green)
                                Text("\(tried.title)未设限，可正常使用。").font(.headline)
                            }
                        }
                        #else
                        if !TimerModel.approved {
                            Label("屏幕使用时间授权已关闭，请家长重新授权。", systemImage: "exclamationmark.triangle")
                                .foregroundStyle(Palette.red)
                        } else if selection.scope == .wholeDevice {
                            Label("整机计时", systemImage: "iphone")
                                .font(.title2.bold())
                            Text(model.locked ? localized("所有可管控的应用和网站已到时。请家长输入密码解除限制。")
                                               : localized("所有应用均可使用。倒计时结束后，将限制可管控的应用和网站。"))
                                .multilineTextAlignment(.center).lineSpacing(4)
                        } else {
                            TokenList(selection: selection)
                        }
                        if selection.preventRemoval && TimerModel.approved {
                            Label("已请求禁止删除 App", systemImage: "shield.lefthalf.filled")
                                .font(.subheadline.weight(.medium))
                        }
                        #endif
                    }
                    .padding(24)
                }
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .foregroundStyle(Palette.ink)
        .presentationDetents([.height(635), .large])
        .presentationBackground(.white)
        .presentationDragIndicator(.visible)
    }
}

#if targetEnvironment(simulator)
private extension SampleApp {
    var title: String {
        switch self {
        case .wechat: return localized("微信")
        case .douyin: return localized("抖音")
        case .maps: return localized("地图")
        case .drawing: return localized("画板")
        case .piano: return localized("钢琴")
        case .books: return localized("阅读")
        case .camera: return localized("相机")
        case .puzzle: return localized("拼图")
        case .calculator: return localized("计算器")
        }
    }

    var symbol: String {
        switch self {
        case .wechat: return "bubble.left.and.bubble.right.fill"
        case .douyin: return "music.note"
        case .maps: return "map.fill"
        case .drawing: return "paintpalette.fill"
        case .piano: return "pianokeys"
        case .books: return "book.fill"
        case .camera: return "camera.fill"
        case .puzzle: return "puzzlepiece.fill"
        case .calculator: return "plus.forwardslash.minus"
        }
    }
}

private struct SampleGrid: View {
    let selection: TimedApps
    let editing: Bool
    let locked: Set<SampleApp>
    let onTap: (SampleApp) -> Void

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: editing ? 8 : 12) {
            ForEach(SampleApp.allCases) { item in
                let selected = selection.scope == .wholeDevice || selection.samples.contains(item)
                let blocked = locked.contains(item)
                Button { onTap(item) } label: {
                    VStack(spacing: editing ? 5 : 9) {
                        Image(systemName: item.symbol).font(.system(size: editing ? 21 : 25, weight: .semibold))
                        Text(item.title).font(.subheadline.bold())
                    }
                    .frame(maxWidth: .infinity, minHeight: editing ? 61 : 76)
                    .background(blocked ? Palette.paleLilac : (selected ? Palette.yellow : Palette.softBlue),
                                in: RoundedRectangle(cornerRadius: 19, style: .continuous))
                    .overlay(alignment: .topTrailing) {
                        if selected {
                            Image(systemName: editing ? "checkmark.circle.fill" : (blocked ? "lock.fill" : "timer"))
                                .font(.caption.bold())
                                .foregroundStyle(Palette.ink)
                                .padding(8)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(ResponsivePress())
                .accessibilityLabel(item.title)
                .accessibilityIdentifier((editing ? "choose." : "try.") + item.rawValue)
                .accessibilityValue(blocked ? localized("已锁定") : (selected ? localized("限时") : localized("未设限")))
                .accessibilityAddTraits(editing && selected ? .isSelected : [])
            }
        }
    }
}
#else
private struct TokenList: View {
    let selection: TimedApps
    var body: some View {
        LazyVStack(alignment: .leading, spacing: 12) {
            ForEach(Array(selection.activities.applicationTokens), id: \.self) { token in
                Label(token)
            }
        }
        .labelStyle(.titleAndIcon)
    }
}
#endif
