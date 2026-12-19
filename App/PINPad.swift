import SwiftUI

struct PINPad: View {
    let changing: Bool
    let mustExist: Bool
    let verified: () -> Void

    private enum Step { case loading, new, confirm, verify, unavailable }
    @State private var step: Step = .loading
    @State private var digits = ""
    @State private var original = ""
    @State private var message = ""
    @State private var wait = 0
    @State private var busy = false
    @State private var verification: Task<Void, Never>?

    private var title: String {
        switch step {
        case .loading: return ""
        case .new: return changing ? localized("设置新密码") : localized("设置家长密码")
        case .confirm: return localized("再次输入密码")
        case .verify: return localized("输入家长密码")
        case .unavailable: return localized("无法读取家长密码")
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            Image(systemName: "lock.fill")
                .font(.system(size: 25, weight: .bold))
                .frame(width: 64, height: 64)
                .background(Palette.yellow, in: Circle())
                .accessibilityHidden(true)
            Text(title)
                .font(.system(.title2, design: .rounded, weight: .bold))
                .padding(.top, 17)
            if step == .unavailable {
                Text("请解锁设备后重试。").padding()
                Button("重试") { Task { await load() } }
            } else if step == .loading {
                ProgressView().padding()
            } else {
                Text(step == .verify ? localized("请输入独立的 6 位密码") : localized("请使用 6 位数字，与手机锁屏密码分开"))
                    .foregroundStyle(Palette.secondary)
                    .font(.subheadline)
                    .padding(.top, 8)
                HStack(spacing: 19) {
                    ForEach(0..<6, id: \.self) { index in
                        Circle()
                            .fill(index < digits.count ? Palette.ink : Palette.line)
                            .frame(width: 15, height: 15)
                    }
                }
                .padding(.top, 28)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("已输入 \(digits.count) 位")
                Text(wait > 0 ? localized("请在 \(wait) 秒后重试") : message)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Palette.red)
                    .frame(minHeight: 49)
                    .sensoryFeedback(.error, trigger: message) { _, value in !value.isEmpty }
                keypad
                    .disabled(busy || wait > 0)
                    .opacity(wait > 0 ? 0.5 : 1)
            }
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 15)
        .multilineTextAlignment(.center)
        .foregroundStyle(Palette.ink)
        .task { await load() }
        .task(id: wait) {
            guard wait > 0 else { return }
            do {
                try await Task.sleep(for: .seconds(1))
                wait = max(wait - 1, 0)
            } catch {}
        }
        .onDisappear {
            verification?.cancel()
            digits = ""
            original = ""
        }
    }

    private var keypad: some View {
        Grid(horizontalSpacing: 14, verticalSpacing: 12) {
            ForEach(0..<3, id: \.self) { row in
                GridRow {
                    ForEach(1...3, id: \.self) { col in
                        number(row * 3 + col)
                    }
                }
            }
            GridRow {
                Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                number(0)
                Button {
                    if !digits.isEmpty { digits.removeLast() }
                    else if step == .confirm {
                        original = ""
                        step = .new
                    }
                } label: {
                    Image(systemName: "delete.left")
                        .font(.system(size: 22, weight: .medium))
                        .frame(maxWidth: .infinity, minHeight: 56)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("删除一位")
                .accessibilityIdentifier("delete")
            }
        }
        .frame(maxWidth: 345)
        .buttonStyle(ResponsivePress())
        .sensoryFeedback(.selection, trigger: digits.count)
    }

    private func number(_ digit: Int) -> some View {
        Button {
            guard digits.count < 6, !busy, wait == 0 else { return }
            message = ""
            digits.append(String(digit))
            if digits.count == 6 {
                busy = true
                verification = Task { await submit() }
            }
        } label: {
            Text(String(digit))
                .font(.system(size: 26, weight: .semibold, design: .rounded))
                .frame(maxWidth: .infinity, minHeight: 56)
                .background(Palette.softBlue, in: RoundedRectangle(cornerRadius: 19, style: .continuous))
                .contentShape(Rectangle())
        }
        .accessibilityIdentifier("digit.\(digit)")
    }

    private func load() async {
        do {
            let pin = try await PINStore.shared.read()
            if pin == nil && (mustExist || changing) {
                step = .unavailable
            } else if pin == nil || changing {
                step = .new
            } else {
                wait = pin?.waitTime(at: .now) ?? 0
                step = .verify
            }
        } catch { step = .unavailable }
    }

    @MainActor
    private func submit() async {
        defer { busy = false; digits = "" }
        do {
            switch step {
            case .new:
                original = digits
                step = .confirm
                return
            case .confirm:
                try await PINStore.shared.set(original, confirmation: digits, replacing: changing)
            case .verify:
                switch try await PINStore.shared.verify(digits) {
                case .accepted: break
                case .incorrect:
                    message = localized("密码不对，请再试一次")
                    return
                case .wait(let seconds):
                    wait = seconds
                    return
                }
            default: return
            }
            try Task.checkCancellation()
            original = ""
            verified()
        } catch ParentPIN.Failure.mismatch {
            original = ""
            step = .new
            message = localized("两次密码不一致，请重新设置")
        } catch is CancellationError {
            return
        } catch {
            step = .unavailable
        }
    }
}
