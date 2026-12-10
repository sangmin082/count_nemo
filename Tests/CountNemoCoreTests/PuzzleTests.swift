import XCTest
@testable import CountNemoCore

final class PuzzleTests: XCTestCase {
    func testCountsEveryRectangle() {
        // n×m 판의 네모는 n(n+1)/2 × m(m+1)/2개
        XCTAssertEqual(Puzzle.rects(rows: 4, cols: 4, cells: [Int](repeating: 0, count: 16)).count, 100)
        XCTAssertEqual(Puzzle.rects(rows: 2, cols: 3, cells: [Int](repeating: 0, count: 6)).count, 18)
    }

    func testSolutionsOnSmallBoard() {
        let puzzle = Puzzle(["1 2",
                             "3 4"], target: 3)
        // 3 한 칸, 1+2 한 줄
        XCTAssertEqual(Set(puzzle.solutions()), [
            Rect(top: 1, left: 0, bottom: 1, right: 0),
            Rect(top: 0, left: 0, bottom: 0, right: 1),
        ])
        XCTAssertEqual(puzzle.answer, 2)
        XCTAssertEqual(Puzzle(["1 2", "3 4"], target: 10).answer, 1)
        XCTAssertEqual(Puzzle(["1 2", "3 4"], target: 8).answer, 0)
    }

    func testBlankCellsMakeMoreRectangles() {
        // 5 옆의 빈칸까지 넓힌 네모도 따로 센다: [5] [5 .] [5 . .]
        XCTAssertEqual(Puzzle(["5 . ."], target: 5).answer, 3)
        // 가운데 5를 품는 네모는 위아래 2×2, 좌우 2×2 = 16개
        let middle = Puzzle([". . .",
                             ". 5 .",
                             ". . ."], target: 5)
        XCTAssertEqual(middle.answer, 16)
        let wide = Puzzle([". . . .",
                           ". 5 . .",
                           ". . . ."], target: 5)
        XCTAssertEqual(wide.answer, 2 * 2 * 2 * 3)
    }

    func testEverySolutionSumsToTarget() {
        for seed in 0..<50 as Range<UInt64> {
            for level in Level.allCases {
                let puzzle = Puzzle.generate(level: level, seed: seed)
                let solutions = puzzle.solutions()
                XCTAssertEqual(Set(solutions).count, solutions.count)
                for rect in solutions {
                    XCTAssertEqual(puzzle.sum(of: rect), puzzle.target)
                }
                // 직접 세어 본 값과 같은가
                var brute = 0
                for entry in Puzzle.rects(rows: puzzle.rows, cols: puzzle.cols, cells: puzzle.cells)
                where puzzle.sum(of: entry.rect) == puzzle.target {
                    XCTAssertEqual(entry.sum, puzzle.target)
                    brute += 1
                }
                XCTAssertEqual(brute, puzzle.answer)
            }
        }
    }

    func testGeneratedPuzzlesFitTheLevel() {
        for level in Level.allCases {
            for seed in 0..<300 as Range<UInt64> {
                let puzzle = Puzzle.generate(level: level, seed: seed)
                XCTAssertEqual(puzzle.rows, level.size)
                XCTAssertEqual(puzzle.cols, level.size)
                XCTAssertTrue(puzzle.cells.allSatisfy { (0...level.maxNumber).contains($0) })
                XCTAssertGreaterThanOrEqual(puzzle.target, level.minTarget)
                XCTAssertGreaterThanOrEqual(puzzle.cells.filter { $0 > 0 }.count, level.minNumbers)
                XCTAssertTrue(level.answerRange.contains(puzzle.answer),
                              "\(level) 씨앗 \(seed): 정답 \(puzzle.answer)")
            }
        }
    }

    func testSameSeedSamePuzzle() {
        for level in Level.allCases {
            XCTAssertEqual(Puzzle.generate(level: level, seed: 7), Puzzle.generate(level: level, seed: 7))
            XCTAssertNotEqual(Puzzle.generate(level: level, seed: 7), Puzzle.generate(level: level, seed: 8))
        }
    }

    /// 난수기와 생성 절차가 바뀌면 버전이 다른 앱끼리 서로 다른 문제를 보게 된다.
    /// UI 테스트도 이 값에 기대고 있다(-uiTestSeed 42).
    func testGeneratorIsPinned() {
        var rng = SeededGenerator(seed: 0)
        XCTAssertEqual(rng.next(), 0xE220_A839_7B1D_CDAF)
        let puzzle = Puzzle.generate(level: .easy, seed: 42)
        XCTAssertEqual(puzzle.cells, PinnedPuzzle.cells)
        XCTAssertEqual(puzzle.target, PinnedPuzzle.target)
        XCTAssertEqual(puzzle.answer, PinnedPuzzle.answer)
    }
}

/// 쉬움 · 씨앗 42
enum PinnedPuzzle {
    static let cells = [2, 0, 0, 3,
                        4, 5, 2, 0,
                        0, 0, 5, 0,
                        4, 0, 1, 3]
    static let target = 6
    static let answer = 5
}
