import SwiftUI

/// 앱 전역 팔레트 — 종이 바탕에 먹색 글씨, 주홍 악센트.
/// 다크모드 분기 없이 하나의 톤으로 고정한 보드게임 룩.
enum Theme {
    static let paper = Color(red: 0.957, green: 0.945, blue: 0.902)     // 배경
    static let ink = Color(red: 0.106, green: 0.118, blue: 0.149)       // 본문 / 숫자
    static let inkSoft = Color(red: 0.106, green: 0.118, blue: 0.149).opacity(0.58)
    static let accent = Color(red: 0.776, green: 0.263, blue: 0.169)    // 주홍: 타깃 넘버·찾은 네모
    static let hairline = Color(red: 0.106, green: 0.118, blue: 0.149).opacity(0.18)
    static let board = Color(red: 0.992, green: 0.988, blue: 0.972)     // 문제 판
    static let gridLine = Color(red: 0.106, green: 0.118, blue: 0.149).opacity(0.32)
    static let card = Color.white.opacity(0.55)
}

/// 본문 버튼: 먹색 테두리의 플랫 버튼
struct InkButtonStyle: ButtonStyle {
    var filled: Bool = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.body, weight: .semibold))
            .padding(.vertical, 12)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity)
            .foregroundStyle(filled ? Theme.paper : Theme.ink)
            .background(
                RoundedRectangle(cornerRadius: 3)
                    .fill(filled ? Theme.ink : .clear)
                    .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(Theme.ink, lineWidth: 1.5))
            )
            .opacity(!isEnabled ? 0.3 : (configuration.isPressed ? 0.6 : 1))
    }
}

/// 엔진 타입의 화면 표기 (엔진은 UI·현지화와 분리되어 있음)
extension Level {
    var label: LocalizedStringKey {
        switch self {
        case .easy: "쉬움"
        case .normal: "보통"
        case .hard: "어려움"
        }
    }
}

/// 난이도 고르기 — 밑줄 친 글자 세 개
struct LevelPicker: View {
    @Binding var level: Level

    var body: some View {
        HStack(spacing: 20) {
            ForEach(Level.allCases, id: \.self) { option in
                let isSelected = level == option
                Button {
                    level = option
                    Haptics.tap()
                } label: {
                    Text(option.label)
                        .font(.system(.subheadline, weight: isSelected ? .bold : .regular))
                        .foregroundStyle(isSelected ? Theme.accent : Theme.inkSoft)
                        .overlay(alignment: .bottom) {
                            if isSelected {
                                Rectangle().fill(Theme.accent).frame(height: 2).offset(y: 4)
                            }
                        }
                }
                .accessibilityIdentifier("level-\(option.rawValue)")
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }
}
