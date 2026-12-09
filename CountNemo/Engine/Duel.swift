import Foundation

/// 버저 대결 한 판의 진행. 플레이어는 0과 1.
///
/// 문제가 나오면 둘 다 네모를 세다가, 다 센 사람이 버저를 누르고 10초 안에 답한다.
/// 틀리면 그 문제에는 다시 도전할 수 없다. 먼저 두 문제를 맞히면 이긴다.
/// 온라인에서는 방장이 이 값을 굴리고, 바뀔 때마다 통째로 상대에게 보낸다.
struct Duel: Codable, Equatable {
    static let winsNeeded = 2
    /// 문제 하나의 제한 시간(초)
    static let problemSeconds: Double = 300
    /// 버저를 누른 뒤 답할 시간(초)
    static let answerSeconds: Double = 10

    enum Phase: String, Codable {
        /// 둘 다 세는 중 — 버저를 누를 수 있다
        case thinking
        /// 버저를 누른 사람이 답하는 중
        case answering
        /// 문제가 끝나 정답을 공개했다
        case revealed
        /// 한 쪽이 두 문제를 맞혀 판이 끝났다
        case finished
    }

    /// 문제가 끝난 까닭
    enum Outcome: String, Codable {
        case solved
        case allWrong
        case timeUp
    }

    /// 가장 최근에 나온 답
    struct Attempt: Codable, Equatable {
        let player: Int
        /// 시간 안에 답하지 못했으면 nil
        let value: Int?
        let correct: Bool
    }

    let level: Level
    /// 몇 번째 문제인가 (1부터)
    private(set) var number = 1
    /// 문제의 씨앗. JSON 숫자로 오가므로 2^53보다 작게 쓴다
    private(set) var seed: UInt64
    /// 이 문제의 정답
    private(set) var answer: Int
    private(set) var scores = [0, 0]
    /// 이 문제에서 이미 틀린 사람
    private(set) var locked = [false, false]
    private(set) var phase = Phase.thinking
    private(set) var answerer: Int?
    /// 문제의 남은 시간. 누가 답하는 동안에는 멈춘다
    private(set) var remaining = Duel.problemSeconds
    private(set) var answerRemaining = Duel.answerSeconds
    private(set) var lastAttempt: Attempt?
    private(set) var outcome: Outcome?
    /// 다음 문제(또는 다음 판)로 넘어갈 준비가 됐는가
    private(set) var ready = [false, false]

    init(level: Level, seed: UInt64) {
        self.level = level
        self.seed = seed
        answer = Puzzle.generate(level: level, seed: seed).answer
    }

    var puzzle: Puzzle { Puzzle.generate(level: level, seed: seed) }

    var winner: Int? {
        phase == .finished ? scores.firstIndex { $0 >= Duel.winsNeeded } : nil
    }

    func canBuzz(_ player: Int) -> Bool {
        phase == .thinking && !locked[player]
    }

    // MARK: - 진행

    @discardableResult
    mutating func buzz(_ player: Int) -> Bool {
        guard canBuzz(player) else { return false }
        phase = .answering
        answerer = player
        answerRemaining = Duel.answerSeconds
        return true
    }

    /// 버저를 누른 사람의 답. 시간이 다 됐으면 value는 nil
    @discardableResult
    mutating func submit(_ player: Int, value: Int?) -> Bool {
        guard phase == .answering, answerer == player else { return false }
        let correct = value == answer
        lastAttempt = Attempt(player: player, value: value, correct: correct)
        answerer = nil
        if correct {
            scores[player] += 1
            outcome = .solved
            phase = scores[player] >= Duel.winsNeeded ? .finished : .revealed
        } else {
            locked[player] = true
            if locked.allSatisfy({ $0 }) {
                outcome = .allWrong
                phase = .revealed
            } else {
                phase = .thinking
            }
        }
        return true
    }

    /// 시간이 흐른다. 상태가 바뀌면(시간 초과) true.
    /// answerGrace: 답이 네트워크를 건너오는 시간만큼 봐주는 여유
    @discardableResult
    mutating func tick(_ seconds: Double, answerGrace: Double = 0) -> Bool {
        switch phase {
        case .thinking:
            remaining = max(0, remaining - seconds)
            guard remaining <= 0 else { return false }
            outcome = .timeUp
            phase = .revealed
            return true
        case .answering:
            answerRemaining -= seconds
            guard answerRemaining <= -answerGrace, let answerer else { return false }
            return submit(answerer, value: nil)
        case .revealed, .finished:
            return false
        }
    }

    /// 화면에 보이는 시계만 흘린다. 상태는 바꾸지 않는다 (방장의 상태를 받아 쓰는 쪽)
    mutating func coast(_ seconds: Double) {
        switch phase {
        case .thinking: remaining = max(0, remaining - seconds)
        case .answering: answerRemaining = max(0, answerRemaining - seconds)
        case .revealed, .finished: break
        }
    }

    /// 다음으로 넘어갈 준비. 둘 다 준비되면 true
    mutating func setReady(_ player: Int) -> Bool {
        guard phase == .revealed || phase == .finished else { return false }
        ready[player] = true
        return ready.allSatisfy { $0 }
    }

    /// 다음 문제를 낸다. 판이 끝났으면 새 판의 첫 문제
    mutating func advance(seed newSeed: UInt64) {
        guard phase == .revealed || phase == .finished else { return }
        if phase == .finished {
            scores = [0, 0]
            number = 1
        } else {
            number += 1
        }
        seed = newSeed
        answer = Puzzle.generate(level: level, seed: newSeed).answer
        locked = [false, false]
        phase = .thinking
        answerer = nil
        remaining = Duel.problemSeconds
        answerRemaining = Duel.answerSeconds
        lastAttempt = nil
        outcome = nil
        ready = [false, false]
    }
}
