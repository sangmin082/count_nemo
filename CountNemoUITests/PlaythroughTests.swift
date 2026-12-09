import XCTest

/// 시뮬레이터에서 실제로 앱을 눌러 보며 주요 흐름을 확인하고 스크린샷을 남긴다.
/// 스크린샷은 xcresult 첨부로 저장되어 ui-tests 워크플로가 아티팩트로 올린다.
///
/// `-uiTestSeed 42`로 문제를 고정한다. 쉬움 · 씨앗 42는 타깃 넘버 6, 정답 5개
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

    // MARK: - 시나리오

    func testHomeAndRules() {
        XCTAssertTrue(app.staticTexts["네모 몇 개"].waitForExistence(timeout: 5))
        shot("01-home")
        tapButton(containing: "규칙 보기")
        XCTAssertTrue(app.staticTexts["다르면 다른 네모"].waitForExistence(timeout: 5))
        shot("02-rules")
        tapButton(containing: "닫기")
    }

    func testSoloRightThenWrong() {
        tap("level-easy")
        tapButton(containing: "혼자 풀기")

        // 첫 문제: 정답 5
        XCTAssertTrue(element("target").waitForExistence(timeout: 5))
        XCTAssertEqual(element("target").label, "6")
        XCTAssertEqual(element("board").value as? String, "2 0 0 3, 4 5 2 0, 0 0 5 0, 4 0 1 3")
        XCTAssertFalse(app.buttons["submit"].isEnabled)
        shot("03-solo-problem")
        tap("key-1")
        tap("key-delete")
        tap("key-5")
        XCTAssertEqual(element("answer").label, "5")
        tap("submit")
        waitForStatus(containing: "정답!")
        XCTAssertTrue(element("solution-index").label.contains("1 / 5"), element("solution-index").label)
        shot("04-solo-correct")
        tap("solution-next")
        XCTAssertTrue(element("solution-index").label.contains("2 / 5"), element("solution-index").label)
        tap("solution-prev")
        tap("solution-prev")
        XCTAssertTrue(element("solution-index").label.contains("5 / 5"), element("solution-index").label)
        shot("05-solo-solution")

        // 둘째 문제: 일부러 틀린다 (정답은 많아야 7개)
        tap("next")
        XCTAssertTrue(element("title").label.contains("2"), element("title").label)
        tap("key-9")
        tap("key-9")
        tap("submit")
        waitForStatus(containing: "오답")
        XCTAssertTrue(element("my-answer").label.contains("99"), element("my-answer").label)
        XCTAssertTrue(element("record").label.contains("연속 0"), element("record").label)
        shot("06-solo-wrong")
    }

    func testHardBoardFits() {
        tap("level-hard")
        tapButton(containing: "혼자 풀기")
        XCTAssertTrue(element("board").waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["key-0"].isHittable, "숫자판이 화면 밖으로 밀려났습니다")
        shot("07-solo-hard")
    }
}
