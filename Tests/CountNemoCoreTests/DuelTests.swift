import XCTest
@testable import CountNemoCore

final class DuelTests: XCTestCase {
    func testCorrectNoneTakesTheProblem() {
        var duel = Duel(level: .easy, seed: 1)
        XCTAssertEqual(duel.answer, duel.puzzle.answer)
        XCTAssertTrue(duel.setFound(0, count: 2))
        XCTAssertFalse(duel.setFound(0, count: 2))                    // 바뀐 게 없다
        XCTAssertFalse(duel.setFound(0, count: duel.answer + 1))      // 정답보다 많이 찾을 수는 없다
        XCTAssertEqual(duel.found, [2, 0])
        XCTAssertTrue(duel.claimNone(0, count: duel.answer))
        XCTAssertEqual(duel.scores, [1, 0])
        XCTAssertEqual(duel.found, [duel.answer, 0])
        XCTAssertEqual(duel.phase, .revealed)
        XCTAssertEqual(duel.outcome, .solved)
        XCTAssertEqual(duel.lastAttempt, Duel.Attempt(player: 0, value: duel.answer, correct: true))
        XCTAssertNil(duel.winner)
        XCTAssertFalse(duel.claimNone(1, count: duel.answer))         // 이미 끝난 문제
        XCTAssertFalse(duel.setFound(1, count: 1))
    }

    func testWrongNoneLocksOutForThisProblemOnly() {
        var duel = Duel(level: .easy, seed: 2)
        XCTAssertTrue(duel.claimNone(1, count: duel.answer - 1))
        XCTAssertEqual(duel.phase, .thinking)
        XCTAssertEqual(duel.locked, [false, true])
        XCTAssertFalse(duel.claimNone(1, count: duel.answer))         // 같은 문제에 다시 도전할 수 없다
        XCTAssertFalse(duel.setFound(1, count: duel.answer))
        XCTAssertTrue(duel.claimNone(0, count: 0))
        XCTAssertEqual(duel.phase, .revealed)                         // 둘 다 틀리면 다음 문제로
        XCTAssertEqual(duel.outcome, .allWrong)
        XCTAssertEqual(duel.scores, [0, 0])

        XCTAssertFalse(duel.setReady(0))
        XCTAssertTrue(duel.setReady(1))
        duel.advance(seed: 3)
        XCTAssertEqual(duel.number, 2)
        XCTAssertEqual(duel.locked, [false, false])
        XCTAssertEqual(duel.found, [0, 0])
        XCTAssertEqual(duel.ready, [false, false])
        XCTAssertNil(duel.outcome)
        XCTAssertNil(duel.lastAttempt)
        XCTAssertEqual(duel.answer, Puzzle.generate(level: .easy, seed: 3).answer)
        XCTAssertTrue(duel.canPlay(1))
    }

    func testTimeUpEndsTheProblem() {
        var duel = Duel(level: .easy, seed: 4)
        XCTAssertFalse(duel.tick(100))
        XCTAssertEqual(duel.remaining, 200)
        duel.claimNone(0, count: 0)
        XCTAssertFalse(duel.tick(199))                                // 한 명이 빠져도 시계는 간다
        XCTAssertTrue(duel.tick(1))
        XCTAssertEqual(duel.phase, .revealed)
        XCTAssertEqual(duel.outcome, .timeUp)
        XCTAssertFalse(duel.claimNone(1, count: duel.answer))
        XCTAssertFalse(duel.tick(10))
    }

    func testCoastOnlyMovesClock() {
        var duel = Duel(level: .easy, seed: 8)
        duel.coast(400)
        XCTAssertEqual(duel.remaining, 0)
        XCTAssertEqual(duel.phase, .thinking)                         // 시간 초과는 방장이 정한다
    }

    func testFirstToTwoWinsAndRematchResets() {
        var duel = Duel(level: .normal, seed: 10)
        duel.claimNone(1, count: duel.answer)
        duel.advance(seed: 11)
        duel.claimNone(0, count: duel.answer)
        duel.advance(seed: 12)
        XCTAssertEqual(duel.scores, [1, 1])
        duel.claimNone(1, count: duel.answer)
        XCTAssertEqual(duel.phase, .finished)
        XCTAssertEqual(duel.winner, 1)
        XCTAssertFalse(duel.canPlay(0))

        XCTAssertFalse(duel.setReady(1))
        XCTAssertTrue(duel.setReady(0))
        duel.advance(seed: 13)
        XCTAssertEqual(duel.scores, [0, 0])
        XCTAssertEqual(duel.number, 1)
        XCTAssertEqual(duel.phase, .thinking)
        XCTAssertNil(duel.winner)
    }

    func testCannotAdvanceMidProblem() {
        var duel = Duel(level: .easy, seed: 6)
        XCTAssertFalse(duel.setReady(0))
        duel.advance(seed: 7)
        XCTAssertEqual(duel.number, 1)
        XCTAssertEqual(duel.seed, 6)
    }

    /// 릴레이 서버(Node)는 JSON을 풀었다가 다시 쓴다 — 그래도 값이 그대로여야 한다
    func testSurvivesJSONRoundTrip() throws {
        var duel = Duel(level: .hard, seed: 4_000_000_000)
        duel.tick(12.25)
        duel.setFound(0, count: 3)
        duel.claimNone(1, count: 2)
        let data = try JSONEncoder().encode(duel)
        XCTAssertEqual(try JSONDecoder().decode(Duel.self, from: data), duel)
        let object = try JSONSerialization.jsonObject(with: data)
        let rewritten = try JSONSerialization.data(withJSONObject: object)
        XCTAssertEqual(try JSONDecoder().decode(Duel.self, from: rewritten), duel)
    }
}
