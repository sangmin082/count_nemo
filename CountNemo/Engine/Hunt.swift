import Foundation

/// 한 문제에서 네모를 만들어 가는 과정: 지금까지 찾은 네모를 기억하고, 새로 만든 네모를 판정한다
struct Hunt: Equatable {
    enum Mark: Equatable {
        /// 합이 타깃 넘버인 새 네모
        case found
        /// 이미 찾은 네모
        case duplicate
        /// 합이 타깃 넘버가 아니다
        case wrongSum(Int)
    }

    let puzzle: Puzzle
    let solutions: [Rect]
    /// 찾은 순서대로
    private(set) var found: [Rect] = []

    init(puzzle: Puzzle) {
        self.puzzle = puzzle
        solutions = puzzle.solutions()
    }

    /// 다 찾았는가 — '없음'이 맞는 답이 되는 때
    var isComplete: Bool { found.count == solutions.count }

    /// 아직 못 찾은 네모
    var missed: [Rect] { solutions.filter { !found.contains($0) } }

    @discardableResult
    mutating func mark(_ rect: Rect) -> Mark {
        let sum = puzzle.sum(of: rect)
        guard sum == puzzle.target else { return .wrongSum(sum) }
        guard !found.contains(rect) else { return .duplicate }
        found.append(rect)
        return .found
    }
}
