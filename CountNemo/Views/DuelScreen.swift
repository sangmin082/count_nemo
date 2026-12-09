import SwiftUI

/// 온라인 버저 대결
struct DuelScreen: View {
    @ObservedObject var model: DuelModel
    @Environment(\.dismiss) private var dismiss
    @State private var showRules = false

    var body: some View {
        ZStack {
            Theme.paper.ignoresSafeArea()
            VStack(spacing: 10) {
                TopBar(title: Text("문제 \(model.duel.number)"), onBack: { dismiss() }, onRules: { showRules = true })

                HStack(spacing: 10) {
                    playerCard(model.me)
                    playerCard(model.opponent)
                }
                .padding(.horizontal, 16)

                TargetHeader(target: model.puzzle.target, remaining: model.duel.remaining)
                    .padding(.horizontal, 20)

                PuzzleBoardView(puzzle: model.puzzle, highlight: model.highlight)
                    .padding(.horizontal, 16)

                Text(status)
                    .font(.system(.subheadline, weight: .semibold))
                    .foregroundStyle(Theme.ink)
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

    // MARK: - 점수

    private func playerCard(_ player: Int) -> some View {
        let isMe = player == model.me
        let isAnswering = model.duel.phase == .answering && model.duel.answerer == player
        let isLocked = model.duel.locked[player] && !model.isProblemOver
        let name: LocalizedStringKey = isMe ? "나" : "상대"
        return HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 3) {
                Text(name)
                    .font(.system(.subheadline, weight: .bold))
                HStack(spacing: 4) {
                    ForEach(0..<Duel.winsNeeded, id: \.self) { k in
                        Rectangle()
                            .fill(k < model.duel.scores[player] ? Theme.accent : .clear)
                            .overlay(Rectangle().strokeBorder(k < model.duel.scores[player] ? Theme.accent : Theme.inkSoft,
                                                              lineWidth: 1.5))
                            .frame(width: 14, height: 14)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityIdentifier(isMe ? "score-me" : "score-opponent")
                .accessibilityLabel(Text(verbatim: "\(model.duel.scores[player])"))
            }
            Spacer(minLength: 0)
            if isLocked {
                Text("오답")
                    .font(.system(size: 11, weight: .heavy))
                    .foregroundStyle(Theme.inkSoft)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .overlay(Capsule().strokeBorder(Theme.inkSoft, lineWidth: 1))
            } else if isAnswering {
                Text("버저")
                    .font(.system(size: 11, weight: .heavy))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Theme.accent))
            }
        }
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 6).fill(Theme.card))
        .overlay(RoundedRectangle(cornerRadius: 6)
            .strokeBorder(isAnswering ? Theme.accent : Theme.hairline, lineWidth: isAnswering ? 1.5 : 1))
    }

    // MARK: - 상태 문구

    private var answerSeconds: Int {
        max(0, Int(model.duel.answerRemaining.rounded(.up)))
    }

    private var status: LocalizedStringKey {
        let duel = model.duel
        if model.opponentLeft { return "상대가 나가서 대결이 끝났습니다" }
        switch duel.phase {
        case .thinking:
            if duel.locked[model.me] { return "틀렸습니다. 이 문제에는 다시 답할 수 없습니다" }
            if duel.locked[model.opponent] { return "상대가 틀렸습니다. 천천히 세어 보세요" }
            return "네모를 다 세었으면 버저를 누르세요"
        case .answering:
            if duel.answerer == model.me { return "\(answerSeconds)초 안에 답하세요" }
            return "상대가 답하는 중 · \(answerSeconds)초"
        case .revealed:
            switch duel.outcome {
            case .some(.solved):
                if duel.lastAttempt?.player == model.me { return "정답! 네모는 \(duel.answer)개" }
                return "상대가 맞혔습니다. 네모는 \(duel.answer)개"
            case .some(.allWrong):
                return "둘 다 틀렸습니다. 네모는 \(duel.answer)개입니다"
            case .some(.timeUp), .none:
                return "시간 종료. 네모는 \(duel.answer)개입니다"
            }
        case .finished:
            if duel.winner == model.me { return "승리! 먼저 두 문제를 맞혔습니다" }
            return "패배. 상대가 먼저 두 문제를 맞혔습니다"
        }
    }

    /// 가장 최근에 나온 답
    private var attemptText: LocalizedStringKey? {
        guard let attempt = model.duel.lastAttempt else { return nil }
        let mine = attempt.player == model.me
        if let value = attempt.value {
            if mine { return "내 답: \(value)" }
            return "상대의 답: \(value)"
        }
        if mine { return "내 답: 시간 초과" }
        return "상대의 답: 시간 초과"
    }

    private var nextTitle: LocalizedStringKey {
        model.duel.phase == .finished ? "한 판 더" : "다음 문제"
    }

    // MARK: - 아래 판

    @ViewBuilder
    private var panel: some View {
        if model.opponentLeft {
            VStack(spacing: 10) {
                if model.isProblemOver {
                    SolutionBrowser(count: model.solutions.count, index: $model.solutionIndex)
                }
                Spacer(minLength: 0)
                Button("나가기") { dismiss() }
                    .buttonStyle(InkButtonStyle())
                    .accessibilityIdentifier("leave")
            }
        } else if model.isAnswering {
            Keypad(text: $model.input) { model.submit() }
        } else if model.isProblemOver {
            VStack(spacing: 10) {
                SolutionBrowser(count: model.solutions.count, index: $model.solutionIndex)
                attemptLine
                Spacer(minLength: 0)
                if model.duel.ready[model.me] {
                    HStack(spacing: 8) {
                        ProgressView().tint(Theme.inkSoft)
                        Text("상대를 기다리는 중…")
                            .font(.footnote)
                            .foregroundStyle(Theme.inkSoft)
                    }
                    .frame(height: 46)
                } else {
                    Button(nextTitle) { model.ready() }
                        .buttonStyle(InkButtonStyle(filled: true))
                        .accessibilityIdentifier("next")
                }
            }
        } else {
            VStack(spacing: 10) {
                attemptLine
                Button {
                    model.buzz()
                } label: {
                    Text("버저")
                        .font(.system(size: 34, weight: .black, design: .serif))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Theme.accent))
                }
                .disabled(!model.canBuzz)
                .opacity(model.canBuzz ? 1 : 0.3)
                .accessibilityIdentifier("buzz")
            }
        }
    }

    @ViewBuilder
    private var attemptLine: some View {
        if let attemptText {
            Text(attemptText)
                .font(.footnote.monospacedDigit())
                .foregroundStyle(Theme.inkSoft)
                .accessibilityIdentifier("attempt")
        }
    }
}
