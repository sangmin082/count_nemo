import SwiftUI

/// 혼자 풀기
struct SoloScreen: View {
    @StateObject private var model: SoloModel
    @Environment(\.dismiss) private var dismiss
    @State private var showRules = false

    init(level: Level) {
        _model = StateObject(wrappedValue: SoloModel(level: level))
    }

    var body: some View {
        ZStack {
            Theme.paper.ignoresSafeArea()
            VStack(spacing: 10) {
                TopBar(title: Text("문제 \(model.number)"), onBack: { dismiss() }, onRules: { showRules = true })

                TargetHeader(target: model.puzzle.target, remaining: model.remaining)
                    .padding(.horizontal, 20)

                PuzzleBoardView(puzzle: model.puzzle, highlight: model.highlight)
                    .padding(.horizontal, 16)

                Text(status)
                    .font(.system(.subheadline, weight: .semibold))
                    .foregroundStyle(model.result == .correct ? Theme.accent : Theme.ink)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 12)
                    .accessibilityIdentifier("status")

                panel
                    .frame(height: 206, alignment: .top)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 8)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showRules) { RulesView() }
    }

    private var status: LocalizedStringKey {
        switch model.result {
        case .none: "합이 \(model.puzzle.target)인 네모는 모두 몇 개일까요?"
        case .some(.correct): "정답! 네모는 \(model.answer)개"
        case .some(.wrong): "오답. 네모는 \(model.answer)개입니다"
        case .some(.timeUp): "시간 종료. 네모는 \(model.answer)개입니다"
        }
    }

    @ViewBuilder
    private var panel: some View {
        if model.result == nil {
            Keypad(text: $model.input) { model.submit() }
        } else {
            VStack(spacing: 10) {
                SolutionBrowser(count: model.solutions.count, index: $model.solutionIndex)

                HStack {
                    if let submitted = model.submitted {
                        Text("내 답 \(submitted)")
                            .accessibilityIdentifier("my-answer")
                    }
                    Spacer()
                    Text("\(model.record.solved) / \(model.record.played) 정답 · 연속 \(model.record.streak)")
                        .accessibilityIdentifier("record")
                }
                .font(.footnote.monospacedDigit())
                .foregroundStyle(Theme.inkSoft)

                Spacer(minLength: 0)

                Button("다음 문제") { model.nextProblem() }
                    .buttonStyle(InkButtonStyle(filled: true))
                    .accessibilityIdentifier("next")
            }
        }
    }
}
