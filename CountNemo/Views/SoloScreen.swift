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

                PuzzleBoardView(puzzle: model.puzzle,
                                found: model.hunt.found,
                                highlight: model.highlight,
                                selection: $model.selection,
                                onMake: onMake)
                    .padding(.horizontal, 16)

                Text(status)
                    .font(.system(.subheadline, weight: .semibold))
                    .foregroundStyle(model.result == .complete ? Theme.accent : Theme.ink)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 12)
                    .accessibilityIdentifier("status")

                panel
                    .frame(height: 150, alignment: .top)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 8)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showRules) { RulesView() }
    }

    private var status: LocalizedStringKey {
        let total = model.hunt.solutions.count
        let missed = model.hunt.missed.count
        switch model.result {
        case .some(.complete): return "정답! 네모 \(total)개를 모두 만들었습니다"
        case .some(.missed): return "아직 \(missed)개가 남아 있었습니다"
        case .some(.timeUp): return "시간 종료. \(missed)개를 못 만들었습니다"
        case .none: break
        }
        if let selection = model.selection {
            return "지금 네모의 합 \(model.puzzle.sum(of: selection))"
        }
        if model.hintSaysNone {
            return "힌트: 더 만들 네모가 없습니다"
        }
        if model.hint != nil {
            return "힌트: 표시된 네모를 만들어 보세요"
        }
        if let mark = model.lastMark {
            return markText(mark, foundCount: model.hunt.found.count)
        }
        return "판을 끌어서 합이 \(model.puzzle.target)인 네모를 만드세요"
    }

    /// 문제가 끝나면 판을 끌 수 없다
    private var onMake: ((Rect) -> Void)? {
        guard model.result == nil else { return nil }
        return { model.make($0) }
    }

    private var reviewTitle: LocalizedStringKey {
        model.hunt.missed.isEmpty ? "만든 네모 다시 보기" : "놓친 네모"
    }

    @ViewBuilder
    private var panel: some View {
        if model.result == nil {
            NoneButtonPanel(foundCount: model.hunt.found.count, isEnabled: true,
                            onHint: { model.requestHint() }) { model.claimNone() }
        } else {
            VStack(spacing: 8) {
                HStack {
                    Text(reviewTitle)
                    Spacer()
                    Text("\(model.record.solved) / \(model.record.played) 정답 · 연속 \(model.record.streak)")
                        .accessibilityIdentifier("record")
                }
                .font(.footnote.monospacedDigit())
                .foregroundStyle(Theme.inkSoft)

                SolutionBrowser(count: model.review.count, index: $model.reviewIndex)

                Spacer(minLength: 0)

                Button("다음 문제") { model.nextProblem() }
                    .buttonStyle(InkButtonStyle(filled: true))
                    .accessibilityIdentifier("next")
            }
        }
    }
}
