import SwiftUI

/// 남은 시간을 분:초로 (올림 — 0:00은 정말 끝났을 때만 보인다)
/// 네모를 만든 순간 판에 잠깐 보여 주는 효과
struct BoardEffect: Equatable {
    /// 방금 찾은 네모(또는 이미 찾았던 네모)를 반짝인다
    var flash: Rect?
    /// 합이 틀린 네모를 잠깐 점선으로 보여 준다
    var miss: Rect?
    var token = 0

    /// 판정에 맞는 효과를 켜고 잠시 뒤 끈다
    @MainActor
    static func show(_ mark: Hunt.Mark?, rect: Rect, in effect: Binding<BoardEffect>) {
        guard let mark else { return }
        var next = BoardEffect(token: effect.wrappedValue.token + 1)
        switch mark {
        case .found, .duplicate: next.flash = rect
        case .wrongSum: next.miss = rect
        }
        let token = next.token
        withAnimation(.easeOut(duration: 0.12)) { effect.wrappedValue = next }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 650_000_000)
            guard effect.wrappedValue.token == token else { return }
            withAnimation(.easeOut(duration: 0.35)) { effect.wrappedValue = BoardEffect(token: token) }
        }
    }
}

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

/// 네모를 만드는 동안의 아래 판: 찾은 개수와 '없음' 버튼
struct NoneButtonPanel: View {
    let foundCount: Int
    let isEnabled: Bool
    /// 힌트 단추를 눌렀을 때. nil이면 단추가 없다 (온라인 대전)
    var onHint: (() -> Void)? = nil
    let onNone: () -> Void

    @ObservedObject private var store = Store.shared

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Text("찾은 네모")
                    .font(.subheadline)
                    .foregroundStyle(Theme.inkSoft)
                Spacer()
                if let onHint {
                    Button(action: onHint) {
                        HStack(spacing: 5) {
                            // 광고를 보고 받는 힌트라는 표시
                            if !store.adsRemoved && !AdConfig.isTesting {
                                Image(systemName: "play.rectangle.fill")
                            }
                            Text("힌트")
                        }
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .overlay(Capsule().strokeBorder(Theme.ink.opacity(0.35), lineWidth: 1))
                        .contentShape(Capsule())
                    }
                    .accessibilityIdentifier("hint")
                    .padding(.trailing, 8)
                }
                Text("\(foundCount)개")
                    .font(.system(size: 22, weight: .black, design: .rounded).monospacedDigit())
                    .foregroundStyle(Theme.ink)
                    .accessibilityIdentifier("found-count")
            }
            .padding(.horizontal, 4)

            Button(action: onNone) {
                VStack(spacing: 3) {
                    Text("없음")
                        .font(.system(size: 26, weight: .black, design: .serif))
                    Text("더 만들 네모가 없으면 누르세요")
                        .font(.caption)
                        .opacity(0.85)
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(RoundedRectangle(cornerRadius: 8).fill(Theme.accent))
            }
            .disabled(!isEnabled)
            .opacity(isEnabled ? 1 : 0.3)
            .accessibilityIdentifier("none")
        }
    }
}

/// 방금 만든 네모의 판정을 한 줄로
func markText(_ mark: Hunt.Mark, foundCount: Int) -> LocalizedStringKey {
    switch mark {
    case .found: return "찾았습니다! 지금까지 \(foundCount)개"
    case .duplicate: return "이미 찾은 네모입니다"
    case .wrongSum(let sum): return "합이 \(sum)입니다. 타깃 넘버가 아닙니다"
    }
}
