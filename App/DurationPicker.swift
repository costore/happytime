import SwiftUI

struct DurationPicker: View {
    @Binding var minutes: Int
    let tileHeight: CGFloat
    let selection: TimedApps?
    let limitsID: String
    let custom: () -> Void
    let editLimits: () -> Void

    @ScaledMetric(relativeTo: .largeTitle) private var numberSize = 39.0
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var customSelected: Bool { !PlaySession.presets.contains(minutes) }

    var body: some View {
        let columns = typeSize.isAccessibilitySize ? 1 : 2
        VStack(spacing: tileHeight < 78 ? 14 : 18) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: columns), spacing: 14) {
                ForEach(PlaySession.presets, id: \.self) { value in
                    tile(value)
                }
            }
            VStack(spacing: 0) {
                MenuButton(title: localized("自定义时间"), icon: "timer", accent: Palette.amber,
                           detail: customSelected ? localized("\(minutes) 分钟") : "",
                           selected: customSelected, action: custom)
                    .accessibilityIdentifier("custom")
                Rectangle().fill(Palette.line).frame(height: 1).padding(.horizontal, 16)
                TimedAppsRow(selection: selection, action: editLimits)
                    .accessibilityIdentifier(limitsID)
            }
            .menuSurface()
        }
        .foregroundStyle(Palette.ink)
        .sensoryFeedback(.selection, trigger: minutes)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.16), value: minutes)
    }

    private func tile(_ value: Int) -> some View {
        let selected = value == minutes
        return Button { minutes = value } label: {
            HStack(alignment: .lastTextBaseline, spacing: 5) {
                Text(verbatim: String(value))
                    .font(.system(size: tileHeight < 78 ? numberSize * 0.90 : numberSize,
                                  weight: .bold, design: .rounded))
                    .monospacedDigit()
                Text("分钟")
                    .font(.system(.callout, design: .rounded, weight: .semibold))
                    .foregroundStyle(selected ? Palette.ink : Palette.secondary)
            }
            .lineLimit(1).minimumScaleFactor(0.65)
            .padding(.vertical, 10)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: tileHeight)
            .background { ChoiceSurface(selected: selected) }
            .overlay(alignment: .topTrailing) {
                if selected { SelectionMark() }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(ResponsivePress())
        .accessibilityLabel("\(value) 分钟")
        .accessibilityIdentifier("duration.\(value)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct CustomDuration: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var input: String
    @FocusState private var editing: Bool
    let choose: (Int) -> Void

    init(minutes: Int, choose: @escaping (Int) -> Void) {
        _input = State(initialValue: PlaySession.presets.contains(minutes) ? "" : String(minutes))
        self.choose = choose
    }

    private var valid: Int? {
        guard let result = Int(input), PlaySession.allowedMinutes.contains(result) else { return nil }
        return result
    }

    var body: some View {
        VStack(spacing: 0) {
            PanelHeader(title: localized("自定义时间")) { dismiss() }
            PanelScroll { _ in
                VStack(spacing: 18) {
                    HStack(alignment: .lastTextBaseline, spacing: 12) {
                        TextField("0", text: $input)
                            .accessibilityLabel("分钟数")
                            .accessibilityIdentifier("custom.input")
                            .keyboardType(.numberPad)
                            .focused($editing)
                            .multilineTextAlignment(.center)
                            .font(.system(size: 46, weight: .bold, design: .rounded))
                            .frame(maxWidth: 158, minHeight: 78)
                            .background(.white, in: RoundedRectangle(cornerRadius: 21))
                            .overlay {
                                RoundedRectangle(cornerRadius: 21)
                                    .strokeBorder(editing ? Palette.blue : Palette.line, lineWidth: 2)
                                    .allowsHitTesting(false)
                            }
                            .onChange(of: input) { _, new in
                                input = String(new.filter { $0.isASCII && $0.isNumber }.prefix(4))
                            }
                        Text("分钟").font(.title3.bold())
                    }
                    Text("可设置 10 至 720 分钟")
                        .font(.callout.weight(.medium))
                        .foregroundStyle(!input.isEmpty && valid == nil ? Palette.red : Palette.secondary)
                    let count = typeSize.isAccessibilitySize ? 1 : (typeSize >= .xLarge ? 2 : 4)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: count),
                              spacing: 12) {
                        ForEach(PlaySession.quickMinutes, id: \.self) { value in
                            let selected = Int(input) == value
                            Button {
                                input = String(value)
                                editing = false
                            } label: {
                                Text("\(value) 分")
                                    .font(.system(.headline, design: .rounded, weight: .bold))
                                    .padding(.vertical, 8)
                                    .frame(maxWidth: .infinity, minHeight: 54)
                                    .background { ChoiceSurface(selected: selected, radius: 18) }
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(ResponsivePress())
                            .accessibilityIdentifier("quick.\(value)")
                            .accessibilityAddTraits(selected ? .isSelected : [])
                        }
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            PrimaryButton(title: localized("确定"), icon: "checkmark", disabled: valid == nil) {
                if let valid {
                    choose(valid)
                    dismiss()
                }
            }
            .accessibilityIdentifier("custom.commit")
            .panelAction()
        }
        .multilineTextAlignment(.center)
        .foregroundStyle(Palette.ink)
        .presentationDetents(typeSize >= .xLarge ? [.large] : [.height(416), .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Palette.panel)
    }
}
