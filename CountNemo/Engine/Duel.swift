import Foundation

/// 온라인 대결 한 판의 진행. 플레이어는 0과 1.
///
/// 같은 문제를 받아 각자 네모를 만들어 나가다가, 더 없다고 생각하면 '없음'을 누른다.
/// 정말 다 찾았으면 그 문제를 가져가고, 남아 있었으면 그 문제에서 빠진다.
/// 먼저 두 문제를 가져가면 이긴다.
/// 온라인에서는 방장이 이 값을 굴리고, 바뀔 때마다 통째로 상대에게 보낸다.
struct Duel: Codable, Equatable {
    static let winsNeeded = 2
    /// 문제 하나의 제한 시간(초)
    static let problemSeconds: Double = 300

    enum Phase: String, Codable {
        /// 네모를 만드는 중
        case thinking
        /// 문제가 끝나 정답을 공개했다
        case revealed
        /// 한 쪽이 두 문제를 가져가 판이 끝났다
        case finished
    }

    /// 문제가 끝난 까닭
    enum Outcome: String, Codable {
        case solved
        case allWrong
        case timeUp
    }

    /// 가장 최근에 누른 '없음'
    struct Attempt: Codable, Equatable {
        let player: Int
        /// 그때까지 찾은 네모의 수
        let value: Int
        let correct: Bool
    }

    let level: Level
    /// 몇 번째 문제인가 (1부터)
    private(set) var number = 1
    /// 문제의 씨앗. JSON 숫자로 오가므로 2^53보다 작게 쓴다
    private(set) var seed: UInt64
    /// 이 문제의 정답(네모의 수)
    private(set) var answer: Int
    private(set) var scores = [0, 0]
    /// 이 문제에서 '없음'을 잘못 눌러 빠진 사람
    private(set) var locked = [false, false]
    /// 각자 지금까지 찾은 네모의 수
    private(set) var found = [0, 0]
    private(set) var phase = Phase.thinking
    private(set) var remaining = Duel.problemSeconds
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

    func canPlay(_ player: Int) -> Bool {
        phase == .thinking && !locked[player]
    }

    // MARK: - 진행

    /// 찾은 네모의 수가 바뀌었다 (상대 화면에 보여 주는 용도)
    @discardableResult
    mutating func setFound(_ player: Int, count: Int) -> Bool {
        guard canPlay(player), (0...answer).contains(count), count != found[player] else { return false }
        found[player] = count
        return true
    }

    /// '없음' — count개를 찾고 더 없다고 했다
    @discardableResult
    mutating func claimNone(_ player: Int, count: Int) -> Bool {
        guard canPlay(player), count >= 0 else { return false }
        found[player] = min(count, answer)
        let correct = count == answer
        lastAttempt = Attempt(player: player, value: count, correct: correct)
        if correct {
            scores[player] += 1
            outcome = .solved
            phase = scores[player] >= Duel.winsNeeded ? .finished : .revealed
        } else {
            locked[player] = true
            if locked.allSatisfy({ $0 }) {
                outcome = .allWrong
                phase = .revealed
            }
        }
        return true
    }

    /// 시간이 흐른다. 상태가 바뀌면(시간 초과) true
    @discardableResult
    mutating func tick(_ seconds: Double) -> Bool {
        guard phase == .thinking else { return false }
        remaining = max(0, remaining - seconds)
        guard remaining <= 0 else { return false }
        outcome = .timeUp
        phase = .revealed
        return true
    }

    /// 화면에 보이는 시계만 흘린다. 상태는 바꾸지 않는다 (방장의 상태를 받아 쓰는 쪽)
    mutating func coast(_ seconds: Double) {
        if phase == .thinking { remaining = max(0, remaining - seconds) }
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
        found = [0, 0]
        phase = .thinking
        remaining = Duel.problemSeconds
        lastAttempt = nil
        outcome = nil
        ready = [false, false]
    }
}
