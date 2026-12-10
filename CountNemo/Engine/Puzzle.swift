import Foundation

/// 격자선을 따라 만든 네모 하나. 네 변 모두 포함(inclusive)한 칸 좌표.
struct Rect: Hashable, Codable {
    let top: Int
    let left: Int
    let bottom: Int
    let right: Int

    /// 드래그의 시작 칸과 끝 칸을 두 꼭짓점으로 하는 네모
    init(from start: (row: Int, col: Int), to end: (row: Int, col: Int)) {
        self.init(top: min(start.row, end.row), left: min(start.col, end.col),
                  bottom: max(start.row, end.row), right: max(start.col, end.col))
    }

    init(top: Int, left: Int, bottom: Int, right: Int) {
        self.top = top
        self.left = left
        self.bottom = bottom
        self.right = right
    }

    var height: Int { bottom - top + 1 }
    var width: Int { right - left + 1 }

    func contains(row: Int, col: Int) -> Bool {
        row >= top && row <= bottom && col >= left && col <= right
    }
}

/// 난이도 — 판 크기와 숫자 범위, 정답 개수의 범위를 정한다
enum Level: String, CaseIterable, Codable {
    case easy, normal, hard

    /// 한 변의 칸 수
    var size: Int {
        switch self {
        case .easy: 4
        case .normal: 5
        case .hard: 6
        }
    }

    /// 칸에 적히는 가장 큰 수
    var maxNumber: Int {
        switch self {
        case .easy: 5
        case .normal: 9
        case .hard: 9
        }
    }

    /// 칸에 숫자가 적힐 확률(%)
    var fillPercent: Int {
        switch self {
        case .easy: 55
        case .normal: 50
        case .hard: 45
        }
    }

    /// 판에 적혀 있어야 하는 숫자의 최소 개수
    var minNumbers: Int {
        size * size * (fillPercent - 15) / 100
    }

    /// 타깃 넘버의 최솟값. 보통·어려움은 숫자 하나로는 만들 수 없게 한다
    var minTarget: Int {
        switch self {
        case .easy: 3
        case .normal: 10
        case .hard: 12
        }
    }

    /// 정답(네모 개수)이 들어와야 하는 범위
    var answerRange: ClosedRange<Int> {
        switch self {
        case .easy: 3...7
        case .normal: 5...11
        case .hard: 8...16
        }
    }
}

/// 어느 기기에서나 같은 씨앗이면 같은 수열을 내는 난수기 (SplitMix64)
struct SeededGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// 0 ..< bound
    mutating func next(below bound: Int) -> Int {
        Int(next() % UInt64(bound))
    }
}

/// 문제 하나: 숫자가 적힌 판과 타깃 넘버
struct Puzzle: Equatable {
    let rows: Int
    let cols: Int
    /// 행 우선 순서. 0은 빈칸
    let cells: [Int]
    let target: Int

    init(rows: Int, cols: Int, cells: [Int], target: Int) {
        precondition(rows > 0 && cols > 0 && cells.count == rows * cols)
        self.rows = rows
        self.cols = cols
        self.cells = cells
        self.target = target
    }

    /// 테스트·예시용: 줄마다 숫자를 적은 판. `.`은 빈칸
    init(_ lines: [String], target: Int) {
        let grid = lines.map { line in
            line.split(separator: " ").map { Int($0) ?? 0 }
        }
        self.init(rows: grid.count, cols: grid[0].count, cells: grid.flatMap { $0 }, target: target)
    }

    func number(row: Int, col: Int) -> Int {
        cells[row * cols + col]
    }

    func sum(of rect: Rect) -> Int {
        var total = 0
        for row in rect.top...rect.bottom {
            for col in rect.left...rect.right {
                total += cells[row * cols + col]
            }
        }
        return total
    }

    /// 안의 숫자를 더하면 타깃 넘버가 되는 모든 네모 (위 → 왼쪽 → 아래 → 오른쪽 순)
    func solutions() -> [Rect] {
        Puzzle.rects(rows: rows, cols: cols, cells: cells).filter { $0.sum == target }.map(\.rect)
    }

    /// 정답: 타깃 넘버를 만드는 네모의 개수
    var answer: Int { solutions().count }

    /// 판 위의 모든 네모와 그 합
    static func rects(rows: Int, cols: Int, cells: [Int]) -> [(rect: Rect, sum: Int)] {
        // prefix[r][c] = (0,0)부터 (r-1,c-1)까지의 합
        var prefix = [[Int]](repeating: [Int](repeating: 0, count: cols + 1), count: rows + 1)
        for row in 0..<rows {
            for col in 0..<cols {
                prefix[row + 1][col + 1] = cells[row * cols + col]
                    + prefix[row][col + 1] + prefix[row + 1][col] - prefix[row][col]
            }
        }
        var result: [(Rect, Int)] = []
        for top in 0..<rows {
            for left in 0..<cols {
                for bottom in top..<rows {
                    for right in left..<cols {
                        let sum = prefix[bottom + 1][right + 1] - prefix[top][right + 1]
                            - prefix[bottom + 1][left] + prefix[top][left]
                        result.append((Rect(top: top, left: left, bottom: bottom, right: right), sum))
                    }
                }
            }
        }
        return result
    }

    // MARK: - 문제 만들기

    /// 씨앗이 같으면 어느 기기에서나 같은 문제가 나온다 (온라인 대전은 씨앗만 주고받는다)
    static func generate(level: Level, seed: UInt64) -> Puzzle {
        var rng = SeededGenerator(seed: seed)
        let size = level.size
        let range = level.answerRange
        let middle = (range.lowerBound + range.upperBound) / 2
        /// 범위에 드는 타깃이 끝내 없을 때 쓸, 범위에 가장 가까웠던 문제
        var fallback: (puzzle: Puzzle, distance: Int)?

        for _ in 0..<400 {
            let cells = (0..<size * size).map { _ in
                rng.next(below: 100) < level.fillPercent ? 1 + rng.next(below: level.maxNumber) : 0
            }
            // 숫자가 너무 드문 판은 싱거워서 버린다
            guard cells.filter({ $0 > 0 }).count >= level.minNumbers else { continue }
            // 합 → 그 합을 만드는 네모의 수
            var counts: [Int: Int] = [:]
            for entry in rects(rows: size, cols: size, cells: cells) where entry.sum >= level.minTarget {
                counts[entry.sum, default: 0] += 1
            }
            let sums = counts.keys.sorted()
            let fitting = sums.filter { range.contains(counts[$0]!) }
            if !fitting.isEmpty {
                let target = fitting[rng.next(below: fitting.count)]
                return Puzzle(rows: size, cols: size, cells: cells, target: target)
            }
            if let closest = sums.min(by: { abs(counts[$0]! - middle) < abs(counts[$1]! - middle) }) {
                let distance = abs(counts[closest]! - middle)
                if fallback == nil || distance < fallback!.distance {
                    fallback = (Puzzle(rows: size, cols: size, cells: cells, target: closest), distance)
                }
            }
        }
        // 숫자가 하나도 없는 판만 400번 나오는 일은 사실상 없지만, 그래도 문제는 돌려준다
        return fallback?.puzzle
            ?? Puzzle(rows: size, cols: size, cells: [Int](repeating: 1, count: size * size), target: level.minTarget)
    }
}
