import XCTest
@testable import CountNemoCore

final class DuelTests: XCTestCase {
    private func wrong(_ duel: Duel) -> Int { duel.answer + 1 }

    func testCorrectAnswerScoresAndReveals() {
        var duel = Duel(level: .easy, seed: 1)
        XCTAssertEqual(duel.answer, duel.puzzle.answer)
        XCTAssertTrue(duel.buzz(0))
        XCTAssertEqual(duel.phase, .answering)
        XCTAssertEqual(duel.answerer, 0)
        XCTAssertFalse(duel.buzz(1))                         // 이미 누가 눌렀다
        XCTAssertFalse(duel.submit(1, value: duel.answer))   // 버저를 누른 사람만 답한다
        XCTAssertTrue(duel.submit(0, value: duel.answer))
        XCTAssertEqual(duel.scores, [1, 0])
        XCTAssertEqual(duel.phase, .revealed)
        XCTAssertEqual(duel.outcome, .solved)
        XCTAssertEqual(duel.lastAttempt, Duel.Attempt(player: 0, value: duel.answer, correct: true))
        XCTAssertNil(duel.winner)
    }

    func testWrongAnswerLocksOutForThisProblemOnly() {
        var duel = Duel(level: .easy, seed: 2)
        duel.buzz(1)
        duel.submit(1, value: wrong(duel))
        XCTAssertEqual(duel.phase, .thinking)
        XCTAssertEqual(duel.locked, [false, true])
        XCTAssertFalse(duel.buzz(1))                         // 같은 문제에 다시 도전할 수 없다
        XCTAssertTrue(duel.buzz(0))
        duel.submit(0, value: wrong(duel))
        XCTAssertEqual(duel.phase, .revealed)                // 둘 다 틀리면 다음 문제로
        XCTAssertEqual(duel.outcome, .allWrong)
        XCTAssertEqual(duel.scores, [0, 0])

        XCTAssertFalse(duel.setReady(0))
        XCTAssertTrue(duel.setReady(1))
        duel.advance(seed: 3)
        XCTAssertEqual(duel.number, 2)
        XCTAssertEqual(duel.locked, [false, false])
        XCTAssertEqual(duel.ready, [false, false])
        XCTAssertNil(duel.outcome)
        XCTAssertNil(duel.lastAttempt)
        XCTAssertEqual(duel.answer, Puzzle.generate(level: .easy, seed: 3).answer)
        XCTAssertTrue(duel.buzz(1))
    }

    func testProblemClockStopsWhileAnswering() {
        var duel = Duel(level: .easy, seed: 4)
        XCTAssertFalse(duel.tick(100))
        XCTAssertEqual(duel.remaining, 200)
        duel.buzz(0)
        XCTAssertFalse(duel.tick(4))
        XCTAssertEqual(duel.remaining, 200)
        XCTAssertEqual(duel.answerRemaining, 6)
        // 10초 안에 답하지 못하면 오답
        XCTAssertTrue(duel.tick(6))
        XCTAssertEqual(duel.lastAttempt, Duel.Attempt(player: 0, value: nil, correct: false))
        XCTAssertEqual(duel.locked, [true, false])
        XCTAssertEqual(duel.phase, .thinking)
        // 5분이 다 가면 정답 없이 끝난다
        XCTAssertFalse(duel.tick(199))
        XCTAssertTrue(duel.tick(1))
        XCTAssertEqual(duel.phase, .revealed)
        XCTAssertEqual(duel.outcome, .timeUp)
        XCTAssertFalse(duel.buzz(1))
        XCTAssertFalse(duel.tick(10))
    }

    func testAnswerGraceDelaysTimeout() {
        var duel = Duel(level: .easy, seed: 5)
        duel.buzz(1)
        XCTAssertFalse(duel.tick(10.5, answerGrace: 1))
        XCTAssertTrue(duel.submit(1, value: duel.answer))    // 여유 안에 도착한 답은 받는다
        XCTAssertEqual(duel.scores, [0, 1])
    }

    func testFirstToTwoWinsAndRematchResets() {
        var duel = Duel(level: .normal, seed: 10)
        duel.buzz(1)
        duel.submit(1, value: duel.answer)
        duel.advance(seed: 11)
        duel.buzz(0)
        duel.submit(0, value: duel.answer)
        duel.advance(seed: 12)
        XCTAssertEqual(duel.scores, [1, 1])
        duel.buzz(1)
        duel.submit(1, value: duel.answer)
        XCTAssertEqual(duel.phase, .finished)
        XCTAssertEqual(duel.winner, 1)
        XCTAssertFalse(duel.buzz(0))

        XCTAssertFalse(duel.setReady(1))
        XCTAssertTrue(duel.setReady(0))
        duel.advance(seed: 13)
        XCTAssertEqual(duel.scores, [0, 0])
        XCTAssertEqual(duel.number, 1)
        XCTAssertEqual(duel.phase, .thinking)
        XCTAssertNil(duel.winner)
    }

    func testCoastOnlyMovesClocks() {
        var duel = Duel(level: .easy, seed: 8)
        duel.coast(400)
        XCTAssertEqual(duel.remaining, 0)
        XCTAssertEqual(duel.phase, .thinking)                // 시간 초과는 방장이 정한다
        duel.buzz(0)
        duel.coast(30)
        XCTAssertEqual(duel.answerRemaining, 0)
        XCTAssertEqual(duel.phase, .answering)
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
        duel.buzz(1)
        duel.submit(1, value: nil)
        duel.buzz(0)
        let data = try JSONEncoder().encode(duel)
        XCTAssertEqual(try JSONDecoder().decode(Duel.self, from: data), duel)
        let object = try JSONSerialization.jsonObject(with: data)
        let rewritten = try JSONSerialization.data(withJSONObject: object)
        XCTAssertEqual(try JSONDecoder().decode(Duel.self, from: rewritten), duel)
    }
}
