import SwiftUI

/// 온라인 대결
struct DuelScreen: View {
    @ObservedObject var model: DuelModel
    @Environment(\.dismiss) private var dismiss
    @State private var effect = BoardEffect()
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

                PuzzleBoardView(puzzle: model.puzzle,
                                found: model.hunt.found,
                                highlight: model.highlight,
                                effect: effect,
                                selection: $model.selection,
                                onMake: onMake)
                    .padding(.horizontal, 16)

                Text(status)
                    .font(.system(.subheadline, weight: .semibold))
                    .foregroundStyle(Theme.ink)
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

    /// 빠졌거나 문제가 끝나면 판을 끌 수 없다
    private var onMake: ((Rect) -> Void)? {
        guard model.canPlay else { return nil }
        return { rect in
            model.make(rect)
            BoardEffect.show(model.lastMark, rect: rect, in: $effect)
        }
    }

    // MARK: - 점수

    private func playerCard(_ player: Int) -> some View {
        let isMe = player == model.me
        let isLocked = model.duel.locked[player] && !model.isProblemOver
        let name: LocalizedStringKey = isMe ? "나" : "상대"
        return HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(name)
                        .font(.system(.subheadline, weight: .bold))
                    if isLocked {
                        Text("탈락")
                            .font(.system(size: 11, weight: .heavy))
                            .foregroundStyle(Theme.inkSoft)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1)
                            .overlay(Capsule().strokeBorder(Theme.inkSoft, lineWidth: 1))
                    }
                }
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
            Text("\(model.duel.found[player])개")
                .font(.system(size: 20, weight: .black, design: .rounded).monospacedDigit())
                .foregroundStyle(isLocked ? Theme.inkSoft : Theme.ink)
                .accessibilityIdentifier(isMe ? "found-me" : "found-opponent")
        }
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 6).fill(Theme.card))
        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Theme.hairline, lineWidth: 1))
    }

    // MARK: - 상태 문구

    private var status: LocalizedStringKey {
        let duel = model.duel
        if model.opponentLeft { return "상대가 나가서 대결이 끝났습니다" }
        switch duel.phase {
        case .thinking:
            if duel.locked[model.me] {
                return "아직 \(model.hunt.missed.count)개가 남아 있었습니다. 이 문제에서는 빠집니다"
            }
            if let selection = model.selection {
                return "지금 네모의 합 \(model.puzzle.sum(of: selection))"
            }
            if let mark = model.lastMark {
                return markText(mark, foundCount: model.hunt.found.count)
            }
            if duel.locked[model.opponent] { return "상대가 틀렸습니다. 천천히 찾아보세요" }
            return "판을 끌어서 합이 \(model.puzzle.target)인 네모를 만드세요"
        case .revealed:
            switch duel.outcome {
            case .some(.solved):
                if duel.lastAttempt?.player == model.me { return "정답! 네모 \(duel.answer)개를 먼저 모두 만들었습니다" }
                return "상대가 먼저 모두 만들었습니다. 네모는 \(duel.answer)개"
            case .some(.allWrong):
                return "둘 다 틀렸습니다. 네모는 \(duel.answer)개입니다"
            case .some(.timeUp), .none:
                return "시간 종료. 네모는 \(duel.answer)개입니다"
            }
        case .finished:
            if duel.winner == model.me { return "승리! 먼저 두 문제를 가져갔습니다" }
            return "패배. 상대가 먼저 두 문제를 가져갔습니다"
        }
    }

    /// 상대가 '없음'을 잘못 눌렀을 때 알려 준다
    private var attemptText: LocalizedStringKey? {
        guard let attempt = model.duel.lastAttempt, !attempt.correct, attempt.player != model.me else { return nil }
        return "상대가 \(attempt.value)개에서 없음을 눌렀지만 더 있었습니다"
    }

    private var nextTitle: LocalizedStringKey {
        model.duel.phase == .finished ? "한 판 더" : "다음 문제"
    }

    private var reviewTitle: LocalizedStringKey {
        model.hunt.missed.isEmpty ? "만든 네모 다시 보기" : "놓친 네모"
    }

    // MARK: - 아래 판

    @ViewBuilder
    private var panel: some View {
        if model.isProblemOver {
            VStack(spacing: 8) {
                Text(reviewTitle)
                    .font(.footnote)
                    .foregroundStyle(Theme.inkSoft)
                    .frame(maxWidth: .infinity, alignment: .leading)
                SolutionBrowser(count: model.review.count, index: $model.reviewIndex)
                Spacer(minLength: 0)
                if model.opponentLeft {
                    leaveButton
                } else if model.duel.ready[model.me] {
                    HStack(spacing: 8) {
                        ProgressView().tint(Theme.inkSoft)
                        Text("상대를 기다리는 중…")
                            .font(.footnote)
                            .foregroundStyle(Theme.inkSoft)
                    }
                    .frame(height: 46)
                } else {
                    Button(nextTitle) {
                        // 한 판이 끝났을 때만 전면 광고를 거친다
                        if model.duel.phase == .finished {
                            AdManager.shared.showInterstitial { model.ready() }
                        } else {
                            model.ready()
                        }
                    }
                        .buttonStyle(InkButtonStyle(filled: true))
                        .accessibilityIdentifier("next")
                }
            }
        } else if model.opponentLeft {
            VStack {
                Spacer(minLength: 0)
                leaveButton
            }
        } else {
            VStack(spacing: 6) {
                if let attemptText {
                    Text(attemptText)
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(Theme.inkSoft)
                        .accessibilityIdentifier("attempt")
                }
                NoneButtonPanel(foundCount: model.hunt.found.count, isEnabled: model.canPlay) { model.claimNone() }
            }
        }
    }

    private var leaveButton: some View {
        Button("나가기") { dismiss() }
            .buttonStyle(InkButtonStyle())
            .accessibilityIdentifier("leave")
    }
}
