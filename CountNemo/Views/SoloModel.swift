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
    /// 오늘의 문제면 날짜 열쇠. nil이면 연습(혼자 풀기)
    let daily: String?
    @Published private(set) var number = 1
    @Published private(set) var hunt: Hunt
    @Published private(set) var remaining = Duel.problemSeconds
    /// nil이면 푸는 중
    @Published private(set) var result: Outcome?
    /// 방금 만든 네모의 판정
    @Published private(set) var lastMark: Hunt.Mark?
    @Published private(set) var record: Stats.Record
    /// 다 만들었을 때 걸린 시간
    @Published private(set) var clearTime: Double?
    /// 이번이 이 난이도의 최고 기록인가
    @Published private(set) var isNewBest = false
    /// 끌고 있는 네모
    @Published var selection: Rect?
    @Published var reviewIndex = 0
    /// 힌트로 보여 주는 네모. 그 네모를 만들 때까지 판에 남는다
    @Published private(set) var hint: Rect?
    /// 힌트를 청했는데 더 만들 네모가 없었다
    @Published private(set) var hintSaysNone = false

    /// 광고가 떠 있는 동안에는 시계를 멈춘다
    private var paused = false
    /// 마지막 전면 광고 뒤로 푼 문제 수
    private var sinceAd = 0
    private var ticker: Task<Void, Never>?

    init(level: Level, daily: String? = nil) {
        self.level = daily == nil ? level : Daily.level
        self.daily = daily
        let seed = daily.map(Daily.seed(for:)) ?? Seeds.make(problem: 1)
        hunt = Hunt(puzzle: Puzzle.generate(level: self.level, seed: seed))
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
        guard result != nil else { return hint }
        guard review.indices.contains(reviewIndex) else { return nil }
        return review[reviewIndex]
    }

    func make(_ rect: Rect) {
        guard result == nil else { return }
        let mark = hunt.mark(rect)
        lastMark = mark
        hintSaysNone = false
        if let hint, hunt.found.contains(hint) { self.hint = nil }
        if mark == .found { Haptics.place() } else { Haptics.tap() }
    }

    /// '없음' — 더 만들 네모가 없다
    func claimNone() {
        guard result == nil else { return }
        finish(hunt.isComplete ? .complete : .missed)
    }

    /// 힌트: 아직 못 만든 네모 하나를 판에 보여 준다. 광고가 켜져 있으면 보상형 광고를 본 뒤에 준다
    func requestHint() {
        guard result == nil, !paused, hint == nil else { return }
        paused = true
        AdManager.shared.showRewarded(reward: { [weak self] in
            guard let self, self.result == nil else { return }
            self.selection = nil
            self.lastMark = nil
            self.hint = self.hunt.missed.first
            self.hintSaysNone = self.hint == nil
        }, finish: { [weak self] in
            self?.paused = false
        })
    }

    /// 다음 문제로. 몇 문제마다 한 번은 전면 광고를 거친다
    func nextProblem() {
        guard result != nil, !paused, daily == nil else { return }
        sinceAd += 1
        guard sinceAd >= AdConfig.problemsPerInterstitial else { return startNextProblem() }
        sinceAd = 0
        paused = true
        AdManager.shared.showInterstitial { [weak self] in
            self?.paused = false
            self?.startNextProblem()
        }
    }

    private func startNextProblem() {
        guard result != nil else { return }
        number += 1
        hunt = Hunt(puzzle: Puzzle.generate(level: level, seed: Seeds.make(problem: number)))
        remaining = Duel.problemSeconds
        result = nil
        lastMark = nil
        selection = nil
        hint = nil
        hintSaysNone = false
        clearTime = nil
        isNewBest = false
        reviewIndex = 0
        startClock()
    }

    private func finish(_ outcome: Outcome) {
        ticker?.cancel()
        selection = nil
        hint = nil
        hintSaysNone = false
        result = outcome
        let elapsed = Duel.problemSeconds - remaining
        if outcome == .complete { clearTime = elapsed }
        if let daily {
            Daily.save(Daily.Result(solved: outcome == .complete, seconds: elapsed), for: daily)
        } else {
            Stats.add(correct: outcome == .complete, level: level)
            if outcome == .complete { isNewBest = Stats.addTime(elapsed, level: level) }
        }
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
        guard result == nil, !paused else { return }
        remaining = max(0, remaining - seconds)
        if remaining <= 0 { finish(.timeUp) }
    }
}
