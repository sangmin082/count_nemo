import XCTest

/// 실제 릴레이 서버로 온라인 대전을 확인한다.
/// 시뮬레이터의 앱이 방을 만들고(방장), 테스트 코드가 별도 WebSocket으로 그 방에 들어가 상대 역할을 한다.
@MainActor
final class OnlinePlayTests: XCTestCase {

    /// 테스트 쪽 상대 플레이어 (서버 프로토콜을 직접 말한다)
    private final class Peer {
        let task: URLSessionWebSocketTask

        init(url: URL) {
            task = URLSession.shared.webSocketTask(with: url)
            task.resume()
        }

        func send(_ json: [String: Any]) async throws {
            let data = try JSONSerialization.data(withJSONObject: json)
            try await task.send(.string(String(decoding: data, as: UTF8.self)))
        }

        func receive() async throws -> [String: Any] {
            guard case .string(let text) = try await task.receive(),
                  let json = try JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any]
            else { return [:] }
            return json
        }

        /// 방장(앱)이 보낸 대결 상태
        func receiveState() async throws -> [String: Any] {
            let message = try await receive()
            let move = message["move"] as? [String: Any] ?? [:]
            return try XCTUnwrap(move["state"] as? [String: Any], "상태가 아니라 \(message)이(가) 왔습니다")
        }

        func act(_ move: [String: Any]) async throws {
            try await send(["type": "move", "move": move])
        }
    }

    private var app: XCUIApplication!

    private func shot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func element(_ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    private func tapButton(containing text: String) {
        let deadline = Date().addingTimeInterval(8)
        while Date() < deadline {
            if let match = app.buttons.allElementsBoundByIndex.first(where: { $0.label.contains(text) }) {
                return match.tap()
            }
            usleep(200_000)
        }
        XCTFail("버튼 없음: \(text)")
    }

    private func tap(_ id: String) {
        let target = app.buttons[id]
        XCTAssertTrue(target.waitForExistence(timeout: 10), "버튼 없음: \(id) — \(element("status").label)")
        target.tap()
    }

    private func waitForStatus(containing text: String, timeout: TimeInterval = 10) {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if element("status").exists, element("status").label.contains(text) { return }
            usleep(200_000)
        }
        XCTFail("상태에 '\(text)' 없음: \(element("status").label)")
    }

    func testDuelAgainstPeer() async throws {
        app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR", "-uiTestSeed", "42"]
        app.launch()

        tap("level-easy")
        tapButton(containing: "온라인 대전")
        shot("11-online-lobby")
        tapButton(containing: "방 만들기")

        // 무료 서버가 잠들어 있으면 깨어나는 데 최대 1분 정도 걸린다
        let codeLabel = app.staticTexts["createdRoomCode"]
        XCTAssertTrue(codeLabel.waitForExistence(timeout: 120), "방코드가 나타나지 않았습니다")
        let code = codeLabel.label
        XCTAssertEqual(code.count, 6)
        shot("12-online-room")

        // 테스트가 상대(참가자, 1번)가 되어 입장
        let peer = Peer(url: URL(string: "wss://reverse-chess-server.onrender.com")!)
        try await peer.send(["type": "join", "code": code, "game": "countnemo"])
        let joined = try await peer.receive()
        XCTAssertEqual(joined["type"] as? String, "joined")
        XCTAssertEqual(joined["player"] as? Int, 1)
        let start = try await peer.receive()
        XCTAssertEqual(start["type"] as? String, "start")

        // 방장이 첫 문제를 보낸다: 쉬움 · 씨앗 42 → 정답 5
        var state = try await peer.receiveState()
        XCTAssertEqual(state["phase"] as? String, "thinking")
        XCTAssertEqual(state["level"] as? String, "easy")
        XCTAssertEqual(state["seed"] as? Int, 42)
        XCTAssertEqual(state["answer"] as? Int, 5)
        XCTAssertTrue(app.buttons["buzz"].waitForExistence(timeout: 10))
        XCTAssertEqual(element("target").label, "6")
        shot("13-duel-thinking")

        // 상대가 버저를 누르고 틀린다 → 상대만 이 문제에서 빠진다
        try await peer.act(["buzz": true])
        state = try await peer.receiveState()
        XCTAssertEqual(state["phase"] as? String, "answering")
        XCTAssertEqual(state["answerer"] as? Int, 1)
        waitForStatus(containing: "상대가 답하는 중")
        XCTAssertFalse(app.buttons["buzz"].isEnabled)
        try await peer.act(["answer": 6])
        state = try await peer.receiveState()
        XCTAssertEqual(state["phase"] as? String, "thinking")
        XCTAssertEqual(state["locked"] as? [Bool], [false, true])
        waitForStatus(containing: "상대가 틀렸습니다")
        XCTAssertTrue(element("attempt").label.contains("6"), element("attempt").label)
        // 틀린 사람의 버저는 받지 않는다
        try await peer.act(["buzz": true])

        // 앱이 버저를 누르고 맞힌다
        tap("buzz")
        state = try await peer.receiveState()
        XCTAssertEqual(state["answerer"] as? Int, 0, "틀린 상대의 버저가 받아들여졌습니다")
        tap("key-5")
        shot("14-duel-answering")
        tap("submit")
        state = try await peer.receiveState()
        XCTAssertEqual(state["phase"] as? String, "revealed")
        XCTAssertEqual(state["outcome"] as? String, "solved")
        XCTAssertEqual(state["scores"] as? [Int], [1, 0])
        waitForStatus(containing: "정답!")
        XCTAssertEqual(element("score-me").label, "1")
        shot("15-duel-correct")

        // 둘 다 준비되면 다음 문제
        tap("next")
        state = try await peer.receiveState()
        XCTAssertEqual(state["ready"] as? [Bool], [true, false])
        XCTAssertEqual(state["number"] as? Int, 1)
        try await peer.act(["ready": true])
        state = try await peer.receiveState()
        XCTAssertEqual(state["number"] as? Int, 2)
        XCTAssertEqual(state["phase"] as? String, "thinking")
        XCTAssertEqual(state["seed"] as? Int, 43)
        XCTAssertEqual(state["locked"] as? [Bool], [false, false])
        let secondAnswer = try XCTUnwrap(state["answer"] as? Int)

        // 이번에는 상대가 맞힌다
        try await peer.act(["buzz": true])
        _ = try await peer.receiveState()
        try await peer.act(["answer": secondAnswer])
        state = try await peer.receiveState()
        XCTAssertEqual(state["scores"] as? [Int], [1, 1])
        XCTAssertEqual(state["phase"] as? String, "revealed")
        waitForStatus(containing: "상대가 맞혔습니다")
        XCTAssertEqual(element("score-opponent").label, "1")
        XCTAssertTrue(element("solution-index").label.contains("/ \(secondAnswer)"), element("solution-index").label)
        shot("16-duel-opponent-correct")

        // 상대가 나가면 앱이 알려 준다
        peer.task.cancel(with: .goingAway, reason: nil)
        // 서버가 끊긴 연결을 알아채는 데 시간이 걸릴 수 있다
        waitForStatus(containing: "상대가 나가서 대결이 끝났습니다", timeout: 45)
        shot("17-duel-left")
        tap("leave")
        XCTAssertTrue(app.staticTexts["네모 몇 개"].waitForExistence(timeout: 5))
    }
}
