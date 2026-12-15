import SwiftUI

/// 규칙 한 장
struct RulesView: View {
    @Environment(\.dismiss) private var dismiss

    private let rules: [(title: LocalizedStringKey, body: LocalizedStringKey)] = [
        ("문제 판과 타깃 넘버", "정사각형 칸으로 된 판이 나옵니다. 일부 칸에는 숫자가 적혀 있고, 판 위에 타깃 넘버가 주어집니다."),
        ("네모 만들기", "판을 손가락으로 끌어 네모(정사각형과 직사각형 모두)를 만듭니다. 안에 든 숫자의 합이 타깃 넘버면 찾은 네모로 남습니다. 빈칸은 0이고, 한 칸은 톡 누르면 됩니다."),
        ("다르면 다른 네모", "같은 숫자를 품고 있어도 위치나 크기가 다르면 다른 네모입니다. 빈칸 쪽으로 넓힌 네모도 따로 만들어야 합니다."),
        ("없음으로 끝내기", "더 만들 네모가 없다고 생각하면 없음을 누릅니다. 정말 다 만들었으면 정답, 하나라도 남아 있었으면 오답입니다. 합이 틀린 네모를 만드는 것은 벌점이 없습니다."),
        ("제한 시간", "문제마다 5분입니다. 없음은 한 번만 누를 수 있습니다."),
        ("오늘의 문제", "날마다 모두에게 같은 보통 문제 하나가 나옵니다. 하루 한 번만 풀 수 있고, 매일 맞히면 연속 기록이 쌓입니다."),
        ("온라인 대전", "같은 문제를 각자 풉니다. 먼저 모두 만들고 없음을 누른 사람이 그 문제를 가져갑니다. 남아 있는데 없음을 누르면 그 문제에서 빠지고, 먼저 두 문제를 가져가면 이깁니다."),
    ]

    private let tips: [LocalizedStringKey] = [
        "숫자 하나짜리 네모부터 찾고, 두 칸, 세 칸으로 넓혀 가면 빠뜨리지 않습니다.",
        "타깃 넘버를 만든 네모 옆에 빈 줄이 있으면, 그 줄까지 넓힌 네모도 정답입니다. 가장 많이 놓치는 곳입니다.",
        "없음은 신중하게. 틀리면 상대는 남은 시간 동안 혼자 천천히 찾을 수 있습니다.",
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    Text("숫자를 더해 타깃 넘버가 되는 네모를 하나도 빠짐없이 만드는 게임입니다.")
                        .font(.system(.body, design: .serif))
                        .foregroundStyle(Theme.inkSoft)

                    example

                    ForEach(rules.indices, id: \.self) { i in
                        HStack(alignment: .firstTextBaseline, spacing: 14) {
                            Text(verbatim: "\(i + 1)")
                                .font(.system(size: 28, weight: .black, design: .serif))
                                .foregroundStyle(Theme.accent)
                                .frame(width: 24, alignment: .leading)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(rules[i].title)
                                    .font(.system(.headline, design: .serif))
                                Text(rules[i].body)
                                    .font(.subheadline)
                                    .foregroundStyle(Theme.inkSoft)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }

                    Rectangle().fill(Theme.hairline).frame(height: 1)

                    Text("요령")
                        .font(.system(.headline, design: .serif))
                    ForEach(tips.indices, id: \.self) { i in
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Text(verbatim: "·").fontWeight(.black)
                            Text(tips[i])
                                .font(.subheadline)
                                .foregroundStyle(Theme.inkSoft)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .foregroundStyle(Theme.ink)
                .padding(24)
            }
            .background(Theme.paper.ignoresSafeArea())
            .navigationTitle(Text("규칙"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("닫기") { dismiss() }
                }
            }
        }
        .tint(Theme.ink)
    }

    /// 예시: 타깃 넘버 5 — 5 한 칸, 2+3, 그리고 각각을 빈칸까지 넓힌 네모
    private var example: some View {
        let puzzle = Puzzle(["5 . 1",
                             "2 3 ."], target: 5)
        let solutions = puzzle.solutions()
        return VStack(alignment: .leading, spacing: 8) {
            Text("예시 · 타깃 넘버 5 → 네모 \(solutions.count)개")
                .font(.system(.subheadline, weight: .bold))
            HStack(spacing: 10) {
                ForEach(solutions, id: \.self) { rect in
                    PuzzleBoardView(puzzle: puzzle, highlight: rect)
                        .frame(maxWidth: 110)
                }
            }
            .accessibilityHidden(true)
        }
    }
}
