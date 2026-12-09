import SwiftUI

/// 혼자 풀기의 화면 진행: 문제마다 5분, 답은 한 번만 낼 수 있다
@MainActor
final class SoloModel: ObservableObject {
    enum Outcome: Equatable {
        case correct
        case wrong
        case timeUp
    }

    let level: Level
    @Published private(set) var number = 1
    @Published private(set) var puzzle: Puzzle
    @Published private(set) var solutions: [Rect]
    @Published private(set) var remaining = Duel.problemSeconds
    /// nil이면 푸는 중
    @Published private(set) var result: Outcome?
    /// 내가 낸 답
    @Published private(set) var submitted: Int?
    @Published private(set) var record: Stats.Record
    @Published var input = ""
    @Published var solutionIndex = 0

    private var ticker: Task<Void, Never>?

    init(level: Level) {
        self.level = level
        let puzzle = Puzzle.generate(level: level, seed: Seeds.make(problem: 1))
        self.puzzle = puzzle
        solutions = puzzle.solutions()
        record = Stats.record(for: level)
        startClock()
    }

    deinit {
        ticker?.cancel()
    }

    var answer: Int { solutions.count }

    /// 정답 공개 중에 판에 표시할 네모
    var highlight: Rect? {
        guard result != nil, solutions.indices.contains(solutionIndex) else { return nil }
        return solutions[solutionIndex]
    }

    func submit() {
        guard result == nil, let value = Int(input) else { return }
        submitted = value
        finish(value == answer ? .correct : .wrong)
    }

    func nextProblem() {
        guard result != nil else { return }
        number += 1
        puzzle = Puzzle.generate(level: level, seed: Seeds.make(problem: number))
        solutions = puzzle.solutions()
        remaining = Duel.problemSeconds
        result = nil
        submitted = nil
        input = ""
        solutionIndex = 0
        startClock()
    }

    private func finish(_ outcome: Outcome) {
        ticker?.cancel()
        result = outcome
        Stats.add(correct: outcome == .correct, level: level)
        record = Stats.record(for: level)
        if outcome == .correct { Haptics.success() } else { Haptics.failure() }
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
