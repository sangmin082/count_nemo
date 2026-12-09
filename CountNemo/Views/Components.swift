import SwiftUI

/// 남은 시간을 분:초로 (올림 — 0:00은 정말 끝났을 때만 보인다)
func clockText(_ seconds: Double) -> String {
    let total = max(0, Int(seconds.rounded(.up)))
    return "\(total / 60):" + (total % 60 < 10 ? "0" : "") + "\(total % 60)"
}

/// 화면 맨 위: 나가기 · 제목 · 규칙
struct TopBar: View {
    let title: Text
    let onBack: () -> Void
    let onRules: () -> Void

    var body: some View {
        HStack {
            Button(action: onBack) {
                Image(systemName: "chevron.left")
                    .font(.system(.body, weight: .semibold))
                    .frame(width: 44, height: 36)
            }
            .accessibilityLabel(Text("나가기"))
            .accessibilityIdentifier("back")
            Spacer()
            title
                .font(.system(.headline, design: .serif))
                .accessibilityIdentifier("title")
            Spacer()
            Button(action: onRules) {
                Image(systemName: "questionmark.circle")
                    .font(.system(.body, weight: .semibold))
                    .frame(width: 44, height: 36)
            }
            .accessibilityLabel(Text("규칙"))
        }
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, 4)
    }
}

/// 타깃 넘버와 남은 시간
struct TargetHeader: View {
    let target: Int
    let remaining: Double

    var body: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 0) {
                Text("타깃 넘버")
                    .font(.caption)
                    .foregroundStyle(Theme.inkSoft)
                Text(verbatim: "\(target)")
                    .font(.system(size: 46, weight: .black, design: .serif))
                    .foregroundStyle(Theme.accent)
                    .accessibilityIdentifier("target")
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 4) {
                Text("남은 시간")
                    .font(.caption)
                    .foregroundStyle(Theme.inkSoft)
                Text(verbatim: clockText(remaining))
                    .font(.system(size: 28, weight: .bold, design: .monospaced))
                    .foregroundStyle(remaining <= 30 ? Theme.accent : Theme.ink)
                    .padding(.bottom, 6)
                    .accessibilityIdentifier("clock")
            }
        }
    }
}

/// 답을 누르는 숫자판
struct Keypad: View {
    @Binding var text: String
    let onSubmit: () -> Void

    private let rows = [[1, 2, 3, 4, 5], [6, 7, 8, 9, 0]]

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Text(verbatim: text.isEmpty ? "?" : text)
                    .font(.system(size: 26, weight: .black, design: .rounded))
                    .foregroundStyle(text.isEmpty ? Theme.inkSoft : Theme.ink)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(RoundedRectangle(cornerRadius: 3).fill(Theme.card))
                    .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(Theme.ink, lineWidth: 1.5))
                    .accessibilityIdentifier("answer")
                key(width: 64, id: "key-delete") {
                    if !text.isEmpty { text.removeLast() }
                } label: {
                    Image(systemName: "delete.left")
                }
                .accessibilityLabel(Text("지우기"))
            }
            ForEach(rows, id: \.self) { row in
                HStack(spacing: 8) {
                    ForEach(row, id: \.self) { digit in
                        key(width: nil, id: "key-\(digit)") {
                            press(digit)
                        } label: {
                            Text(verbatim: "\(digit)")
                        }
                    }
                }
            }
            Button("답 제출", action: onSubmit)
                .buttonStyle(InkButtonStyle(filled: true))
                .disabled(text.isEmpty)
                .accessibilityIdentifier("submit")
        }
    }

    private func press(_ digit: Int) {
        if text == "0" {
            text = "\(digit)"
        } else if text.count < 3 {
            text += "\(digit)"
        }
    }

    private func key<Label: View>(width: CGFloat?, id: String, action: @escaping () -> Void,
                                  @ViewBuilder label: () -> Label) -> some View {
        Button {
            action()
            Haptics.tap()
        } label: {
            label()
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundStyle(Theme.ink)
                .frame(maxWidth: width == nil ? .infinity : nil)
                .frame(width: width, height: 44)
                .background(RoundedRectangle(cornerRadius: 3).fill(Theme.card))
                .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(Theme.hairline, lineWidth: 1))
                .contentShape(Rectangle())
        }
        .accessibilityIdentifier(id)
    }
}

/// 정답 공개 뒤 네모를 하나씩 넘겨 본다
struct SolutionBrowser: View {
    let count: Int
    @Binding var index: Int

    var body: some View {
        HStack {
            arrow("chevron.left", id: "solution-prev") { index = (index + count - 1) % count }
            Spacer()
            if count > 0 {
                Text("네모 \(index + 1) / \(count)")
                    .font(.system(.subheadline, design: .rounded, weight: .bold).monospacedDigit())
                    .foregroundStyle(Theme.ink)
                    .accessibilityIdentifier("solution-index")
            } else {
                Text("만들 수 있는 네모가 없습니다")
                    .font(.subheadline)
                    .foregroundStyle(Theme.inkSoft)
            }
            Spacer()
            arrow("chevron.right", id: "solution-next") { index = (index + 1) % count }
        }
        .padding(.horizontal, 6)
        .background(RoundedRectangle(cornerRadius: 3).fill(Theme.card))
        .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(Theme.hairline, lineWidth: 1))
    }

    private func arrow(_ symbol: String, id: String, action: @escaping () -> Void) -> some View {
        Button {
            action()
            Haptics.tap()
        } label: {
            Image(systemName: symbol)
                .font(.system(.body, weight: .bold))
                .foregroundStyle(Theme.ink)
                .frame(width: 52, height: 44)
                .contentShape(Rectangle())
        }
        .disabled(count < 2)
        .opacity(count < 2 ? 0.3 : 1)
        .accessibilityIdentifier(id)
    }
}
