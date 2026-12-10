import SwiftUI

/// 혼자 풀기의 화면 진행: 문제마다 5분, 네모를 만들어 나가다가 '없음'으로 끝낸다
@MainActor
final class SoloModel: ObservableObject {
    enum Outcome: Equatable {
        /// 다 찾고 '없음'을 눌렀다
        case complete
        /// 남아 있는데 '없음'을 눌렀다
        case missed
        case timeUp
    }

    let level: Level
    @Published private(set) var number = 1
    @Published private(set) var hunt: Hunt
    @Published private(set) var remaining = Duel.problemSeconds
    /// nil이면 푸는 중
    @Published private(set) var result: Outcome?
    /// 방금 만든 네모의 판정
    @Published private(set) var lastMark: Hunt.Mark?
    @Published private(set) var record: Stats.Record
    /// 끌고 있는 네모
    @Published var selection: Rect?
    @Published var reviewIndex = 0

    private var ticker: Task<Void, Never>?

    init(level: Level) {
        self.level = level
        hunt = Hunt(puzzle: Puzzle.generate(level: level, seed: Seeds.make(problem: 1)))
        record = Stats.record(for: level)
        startClock()
    }

    deinit {
        ticker?.cancel()
    }

    var puzzle: Puzzle { hunt.puzzle }

    /// 끝난 뒤 넘겨 볼 네모: 놓친 것이 있으면 놓친 것만, 없으면 전부
    var review: [Rect] {
        let missed = hunt.missed
        return missed.isEmpty ? hunt.solutions : missed
    }

    /// 정답 공개 중에 판에 강조할 네모
    var highlight: Rect? {
        guard result != nil, review.indices.contains(reviewIndex) else { return nil }
        return review[reviewIndex]
    }

    func make(_ rect: Rect) {
        guard result == nil else { return }
        let mark = hunt.mark(rect)
        lastMark = mark
        if mark == .found { Haptics.place() } else { Haptics.tap() }
    }

    /// '없음' — 더 만들 네모가 없다
    func claimNone() {
        guard result == nil else { return }
        finish(hunt.isComplete ? .complete : .missed)
    }

    func nextProblem() {
        guard result != nil else { return }
        number += 1
        hunt = Hunt(puzzle: Puzzle.generate(level: level, seed: Seeds.make(problem: number)))
        remaining = Duel.problemSeconds
        result = nil
        lastMark = nil
        selection = nil
        reviewIndex = 0
        startClock()
    }

    private func finish(_ outcome: Outcome) {
        ticker?.cancel()
        selection = nil
        result = outcome
        Stats.add(correct: outcome == .complete, level: level)
        record = Stats.record(for: level)
        if outcome == .complete { Haptics.success() } else { Haptics.failure() }
    }

    private func startClock() {
        ticker?.cancel()
        ticker = Task { [weak self] in
            var last = Date()
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 100_000_000)
                guard !Task.isCancelled, let self else { return }
                let now = Date()
                self.tick(now.timeIntervalSince(last))
                last = now
            }
        }
    }

    private func tick(_ seconds: Double) {
        guard result == nil else { return }
        remaining = max(0, remaining - seconds)
        if remaining <= 0 { finish(.timeUp) }
    }
}
