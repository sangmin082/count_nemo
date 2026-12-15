import XCTest

/// 시뮬레이터에서 실제로 앱을 눌러 보며 주요 흐름을 확인하고 스크린샷을 남긴다.
/// 스크린샷은 xcresult 첨부로 저장되어 ui-tests 워크플로가 아티팩트로 올린다.
///
/// `-uiTestSeed 42`로 문제를 고정한다. 쉬움 · 씨앗 42는 타깃 넘버 6, 네모 5개
/// (엔진 테스트 `testGeneratorIsPinned`가 같은 값을 붙잡고 있다).
final class PlaythroughTests: XCTestCase {

    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR", "-uiTestSeed", "42"]
        app.launch()
    }

    // MARK: - 도우미

    private func shot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// 라벨에 글자가 든 버튼. 한글은 NSPredicate CONTAINS가 못 미더워 Swift 문자열로 거른다.
    private func tapButton(containing text: String, file: StaticString = #filePath, line: UInt = #line) {
        let deadline = Date().addingTimeInterval(8)
        while Date() < deadline {
            if let match = app.buttons.allElementsBoundByIndex.first(where: { $0.label.contains(text) }) {
                match.tap()
                return
            }
            usleep(200_000)
        }
        XCTFail("버튼 없음: \(text)", file: file, line: line)
    }

    private func element(_ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    private func tap(_ id: String, timeout: TimeInterval = 10, file: StaticString = #filePath, line: UInt = #line) {
        let target = app.buttons[id]
        XCTAssertTrue(target.waitForExistence(timeout: timeout), "버튼 없음: \(id)", file: file, line: line)
        target.tap()
    }

    private func waitForStatus(containing text: String, timeout: TimeInterval = 10,
                               file: StaticString = #filePath, line: UInt = #line) {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if element("status").exists, element("status").label.contains(text) { return }
            usleep(200_000)
        }
        XCTFail("상태에 '\(text)' 없음: \(element("status").label)", file: file, line: line)
    }

    /// 판 위에서 (top,left) 칸부터 (bottom,right) 칸까지 끌어 네모를 만든다. 한 칸이면 누른다
    private func make(_ top: Int, _ left: Int, _ bottom: Int, _ right: Int, size: Int = 4) {
        let board = element("board")
        XCTAssertTrue(board.waitForExistence(timeout: 5))
        func point(_ row: Int, _ col: Int) -> XCUICoordinate {
            board.coordinate(withNormalizedOffset: CGVector(dx: (Double(col) + 0.5) / Double(size),
                                                            dy: (Double(row) + 0.5) / Double(size)))
        }
        if top == bottom, left == right {
            point(top, left).tap()
        } else {
            point(top, left).press(forDuration: 0.2, thenDragTo: point(bottom, right))
        }
    }

    // MARK: - 시나리오

    func testHomeAndRules() {
        XCTAssertTrue(app.staticTexts["네모 만들기"].waitForExistence(timeout: 5))
        shot("01-home")
        tapButton(containing: "규칙 보기")
        XCTAssertTrue(app.staticTexts["다르면 다른 네모"].waitForExistence(timeout: 5))
        shot("02-rules")
        tapButton(containing: "닫기")
    }

    func testSoloCompleteThenMissed() {
        tap("level-easy")
        tapButton(containing: "혼자 풀기")

        // 첫 문제: 타깃 넘버 6, 네모 5개
        XCTAssertTrue(element("target").waitForExistence(timeout: 5))
        XCTAssertEqual(element("target").label, "6")
        XCTAssertEqual(element("board").value as? String, "2 0 0 3, 4 5 2 0, 0 0 5 0, 4 0 1 3")
        shot("03-solo-problem")

        // 합이 틀린 네모는 그냥 넘어간다
        make(1, 1, 1, 1)
        waitForStatus(containing: "합이 5")
        XCTAssertEqual(element("found-count").label, "0개")

        make(0, 0, 1, 0)                       // 2 + 4
        waitForStatus(containing: "찾았습니다")
        XCTAssertEqual(element("found-count").label, "1개")
        make(1, 0, 0, 0)                       // 거꾸로 끌어도 같은 네모
        waitForStatus(containing: "이미 찾은")
        XCTAssertEqual(element("found-count").label, "1개")
        make(0, 0, 2, 0)                       // 빈칸까지 넓힌 네모
        make(0, 3, 3, 3)                       // 3 + 3
        make(2, 2, 3, 2)                       // 5 + 1
        XCTAssertEqual(element("found-count").label, "4개")
        shot("04-solo-making")
        make(2, 1, 3, 2)                       // 빈 줄을 품은 5 + 1
        XCTAssertEqual(element("found-count").label, "5개")
        tap("none")
        waitForStatus(containing: "정답!")
        XCTAssertTrue(element("solution-index").label.contains("1 / 5"), element("solution-index").label)
        tap("solution-next")
        XCTAssertTrue(element("solution-index").label.contains("2 / 5"), element("solution-index").label)
        shot("05-solo-complete")

        // 둘째 문제: 하나만 만들고 없음 → 남은 둘을 보여 준다
        tap("next")
        XCTAssertTrue(element("title").label.contains("2"), element("title").label)
        XCTAssertEqual(element("board").value as? String, "4 0 0 0, 0 2 0 0, 0 0 2 0, 4 5 4 3")
        make(0, 0, 3, 0)                       // 4 + 4
        XCTAssertEqual(element("found-count").label, "1개")
        tap("none")
        waitForStatus(containing: "아직 2개가 남아")
        XCTAssertTrue(element("solution-index").label.contains("1 / 2"), element("solution-index").label)
        XCTAssertTrue(element("record").label.contains("연속 0"), element("record").label)
        shot("06-solo-missed")
    }

    /// 테스트에서는 광고 없이 힌트가 바로 나온다
    func testHint() {
        tap("level-easy")
        tapButton(containing: "혼자 풀기")
        XCTAssertTrue(element("board").waitForExistence(timeout: 5))
        tap("hint")
        waitForStatus(containing: "표시된 네모")
        shot("08-solo-hint")
        make(0, 0, 1, 0)
        waitForStatus(containing: "찾았습니다")
        XCTAssertEqual(element("found-count").label, "1개")
    }

    /// 스토어 미리보기·심사용 영상으로 쓰는 한 판. release 워크플로가 이 테스트만 돌리며 화면을 녹화한다
    func testReviewVideo() {
        XCTAssertTrue(app.staticTexts["네모 만들기"].waitForExistence(timeout: 5))
        sleep(2)
        tap("level-easy")
        tapButton(containing: "혼자 풀기")
        XCTAssertTrue(element("board").waitForExistence(timeout: 5))
        sleep(1)
        make(1, 1, 1, 1)                       // 합이 틀린 네모
        make(0, 0, 1, 0)
        make(0, 0, 2, 0)
        make(0, 3, 3, 3)
        make(2, 2, 3, 2)
        make(2, 1, 3, 2)
        sleep(1)
        tap("none")
        waitForStatus(containing: "정답!")
        sleep(1)
        tap("solution-next")
        tap("solution-next")
        tap("next")
        sleep(1)
        make(0, 0, 3, 0)
        make(0, 0, 2, 2)
        make(0, 0, 2, 3)
        tap("none")
        waitForStatus(containing: "정답!")
        sleep(3)
    }

    /// 오늘의 문제: 한 번 풀면 홈에서 결과만 보이고 다시 열 수 없다.
    /// 이름순으로 맨 뒤에 돌게 한다 — 먼저 돌면 다른 테스트의 홈 스크린샷이 "푼 뒤" 모습이 된다
    func testTodayPuzzle() {
        let daily = app.buttons["daily"]
        if daily.waitForExistence(timeout: 5) {
            daily.tap()
            XCTAssertTrue(element("title").waitForExistence(timeout: 5))
            XCTAssertTrue(element("title").label.contains("오늘의 문제"), element("title").label)
            shot("09-daily")
            tap("none")
            waitForStatus(containing: "남아")
            XCTAssertTrue(element("record").label.contains("연속 0일"), element("record").label)
            tap("home")
        }
        XCTAssertTrue(element("daily-done").waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["daily"].exists)
    }

    func testHardBoardFits() {
        tap("level-hard")
        tapButton(containing: "혼자 풀기")
        XCTAssertTrue(element("board").waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["none"].isHittable, "없음 버튼이 화면 밖으로 밀려났습니다")
        shot("07-solo-hard")
    }
}
