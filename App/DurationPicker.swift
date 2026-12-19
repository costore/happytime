import SwiftUI

struct DurationGrid: View {
    @Binding var minutes: Int
    var tileHeight: CGFloat
    let custom: () -> Void

    private var customSelected: Bool { !PlaySession.presets.contains(minutes) }

    var body: some View {
        VStack(spacing: 14) {
            Grid(horizontalSpacing: 14, verticalSpacing: 14) {
                ForEach([0, 2], id: \.self) { start in
                    GridRow {
                        ForEach(PlaySession.presets[start...(start + 1)], id: \.self) { value in
                            tile(value)
                        }
                    }
                }
            }
            Button(action: custom) {
                HStack(spacing: 11) {
                    Image(systemName: "timer")
                        .font(.system(size: 19, weight: .medium))
                    Text("自定义时间").font(.body.weight(.semibold))
                    Spacer()
                    if customSelected {
                        Text("\(minutes) 分钟").font(.headline.monospacedDigit())
                    }
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Palette.secondary)
                }
                .padding(.horizontal, 19)
                .frame(minHeight: tileHeight < 80 ? 50 : 58)
                .background(customSelected ? Palette.yellow : .white,
                            in: RoundedRectangle(cornerRadius: 19, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 19, style: .continuous)
                        .strokeBorder(customSelected ? Palette.ink : Palette.line,
                                      lineWidth: customSelected ? 2.5 : 1.5)
                }
                .contentShape(Rectangle())
            }
            .accessibilityIdentifier("custom")
            .accessibilityAddTraits(customSelected ? .isSelected : [])
        }
        .foregroundStyle(Palette.ink)
        .buttonStyle(ResponsivePress())
        .sensoryFeedback(.selection, trigger: minutes)
        .animation(.easeInOut(duration: 0.16), value: minutes)
    }

    private func tile(_ value: Int) -> some View {
        let selected = value == minutes
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        return Button { minutes = value } label: {
            HStack(alignment: .lastTextBaseline, spacing: 5) {
                Text("\(value)")
                    .font(.system(size: tileHeight < 80 ? 32 : 40, weight: .bold, design: .rounded))
                    .monospacedDigit()
                Text("分钟").font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(selected ? Palette.ink : Palette.secondary)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.76)
            .padding(.horizontal, 9)
            .frame(maxWidth: .infinity, minHeight: tileHeight)
            .background(selected ? Palette.yellow : Palette.softBlue, in: shape)
            .overlay {
                if selected { shape.strokeBorder(Palette.ink, lineWidth: 2.5) }
            }
            .overlay(alignment: .topTrailing) {
                if selected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 17, weight: .bold))
                        .padding(9)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(shape)
        }
        .accessibilityLabel("\(value) 分钟")
        .accessibilityIdentifier("duration.\(value)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct CustomDuration: View {
    @Environment(\.dismiss) private var dismiss
    @State private var input = ""
    let choose: (Int) -> Void

    private var valid: Int? {
        guard let result = Int(input), PlaySession.allowedMinutes.contains(result) else { return nil }
        return result
    }

    var body: some View {
        VStack(spacing: 0) {
            PanelHeader(title: localized("自定义时间")) { dismiss() }
            ScrollView {
                VStack(spacing: 18) {
                    HStack(alignment: .lastTextBaseline) {
                        TextField("0", text: $input)
                            .accessibilityLabel("分钟数")
                            .accessibilityIdentifier("custom.input")
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.center)
                            .font(.system(size: 46, weight: .bold, design: .rounded))
                            .frame(width: 143, height: 68)
                            .background(Palette.softBlue, in: RoundedRectangle(cornerRadius: 17))
                            .onChange(of: input) { _, new in
                                input = String(new.filter { $0.isASCII && $0.isNumber }.prefix(4))
                            }
                        Text("分钟").font(.headline)
                    }
                    .padding(.top, 8)
                    Text("可设置 1 至 720 分钟")
                        .font(.subheadline)
                        .foregroundStyle(!input.isEmpty && valid == nil ? Palette.red : Palette.secondary)
                    HStack(spacing: 10) {
                        ForEach([1, 5, 15, 45], id: \.self) { value in
                            Button {
                                input = String(value)
                            } label: {
                                Text("\(value) 分").font(.subheadline.bold())
                                    .frame(maxWidth: .infinity, minHeight: 44)
                                    .background(Int(input) == value ? Palette.yellow : Palette.softBlue,
                                                in: Capsule())
                            }
                            .accessibilityIdentifier("quick.\(value)")
                        }
                    }
                    PrimaryButton(title: localized("确定"), disabled: valid == nil) {
                        if let valid {
                            choose(valid)
                            dismiss()
                        }
                    }
                    .accessibilityIdentifier("custom.commit")
                    .padding(.top, 6)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 20)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .foregroundStyle(Palette.ink)
        .presentationDetents([.height(380), .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(.white)
    }
}
