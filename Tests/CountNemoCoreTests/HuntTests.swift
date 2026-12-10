import XCTest
@testable import CountNemoCore

final class HuntTests: XCTestCase {
    func testRectFromDragCorners() {
        // 어느 방향으로 끌어도 같은 네모
        XCTAssertEqual(Rect(from: (2, 3), to: (0, 1)), Rect(top: 0, left: 1, bottom: 2, right: 3))
        XCTAssertEqual(Rect(from: (0, 3), to: (2, 1)), Rect(top: 0, left: 1, bottom: 2, right: 3))
        XCTAssertEqual(Rect(from: (1, 1), to: (1, 1)), Rect(top: 1, left: 1, bottom: 1, right: 1))
    }

    func testMarkJudgesEachRectangle() {
        var hunt = Hunt(puzzle: Puzzle(["5 . 1",
                                        "2 3 ."], target: 5))
        XCTAssertEqual(hunt.solutions.count, 4)
        XCTAssertFalse(hunt.isComplete)
        XCTAssertEqual(hunt.mark(Rect(top: 0, left: 0, bottom: 0, right: 0)), .found)
        XCTAssertEqual(hunt.mark(Rect(top: 0, left: 0, bottom: 0, right: 0)), .duplicate)
        XCTAssertEqual(hunt.mark(Rect(top: 0, left: 0, bottom: 0, right: 2)), .wrongSum(6))
        XCTAssertEqual(hunt.mark(Rect(top: 1, left: 2, bottom: 1, right: 2)), .wrongSum(0))
        XCTAssertEqual(hunt.found.count, 1)
        XCTAssertEqual(hunt.missed.count, 3)
        // 같은 숫자를 품어도 빈칸까지 넓히면 다른 네모
        XCTAssertEqual(hunt.mark(Rect(top: 0, left: 0, bottom: 0, right: 1)), .found)
        XCTAssertEqual(hunt.mark(Rect(top: 1, left: 0, bottom: 1, right: 1)), .found)
        XCTAssertFalse(hunt.isComplete)
        XCTAssertEqual(hunt.missed, [Rect(top: 1, left: 0, bottom: 1, right: 2)])
        XCTAssertEqual(hunt.mark(Rect(top: 1, left: 0, bottom: 1, right: 2)), .found)
        XCTAssertTrue(hunt.isComplete)
        XCTAssertTrue(hunt.missed.isEmpty)
    }
}
