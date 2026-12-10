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

    /// 판 위에서 (top,left) 칸부터 (bottom,right) 칸까지 끌어 네모를 만든다
    private func make(_ top: Int, _ left: Int, _ bottom: Int, _ right: Int, size: Int = 4) {
        let board = element("board")
        func point(_ row: Int, _ col: Int) -> XCUICoordinate {
            board.coordinate(withNormalizedOffset: CGVector(dx: (Double(col) + 0.5) / Double(size),
                                                            dy: (Double(row) + 0.5) / Double(size)))
        }
        point(top, left).press(forDuration: 0.2, thenDragTo: point(bottom, right))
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

        // 방장이 첫 문제를 보낸다: 쉬움 · 씨앗 42 → 네모 5개
        var state = try await peer.receiveState()
        XCTAssertEqual(state["phase"] as? String, "thinking")
        XCTAssertEqual(state["level"] as? String, "easy")
        XCTAssertEqual(state["seed"] as? Int, 42)
        XCTAssertEqual(state["answer"] as? Int, 5)
        XCTAssertTrue(app.buttons["none"].waitForExistence(timeout: 10))
        XCTAssertEqual(element("target").label, "6")
        shot("13-duel-start")

        // 상대가 둘을 찾은 뒤 없음을 잘못 누른다 → 상대만 이 문제에서 빠진다
        try await peer.act(["count": 2])
        state = try await peer.receiveState()
        XCTAssertEqual(state["found"] as? [Int], [0, 2])
        try await peer.act(["done": 2])
        state = try await peer.receiveState()
        XCTAssertEqual(state["phase"] as? String, "thinking")
        XCTAssertEqual(state["locked"] as? [Bool], [false, true])
        XCTAssertTrue(element("attempt").waitForExistence(timeout: 10))
        XCTAssertTrue(element("attempt").label.contains("2"), element("attempt").label)
        XCTAssertEqual(element("found-opponent").label, "2개")
        // 빠진 사람의 없음은 받지 않는다
        try await peer.act(["done": 5])

        // 앱이 네모 다섯 개를 모두 만든다 — 만들 때마다 개수가 상대에게 간다
        let boxes = [(0, 0, 1, 0), (0, 0, 2, 0), (0, 3, 3, 3), (2, 2, 3, 2), (2, 1, 3, 2)]
        for (k, box) in boxes.enumerated() {
            make(box.0, box.1, box.2, box.3)
            state = try await peer.receiveState()
            XCTAssertEqual(state["found"] as? [Int], [k + 1, 2], "빠진 상대의 없음이 받아들여졌거나 개수가 어긋났습니다")
            XCTAssertEqual(state["phase"] as? String, "thinking")
        }
        XCTAssertEqual(element("found-me").label, "5개")
        shot("14-duel-making")
        tap("none")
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
        XCTAssertEqual(state["found"] as? [Int], [0, 0])
        let secondAnswer = try XCTUnwrap(state["answer"] as? Int)

        // 이번에는 상대가 먼저 모두 만든다
        try await peer.act(["done": secondAnswer])
        state = try await peer.receiveState()
        XCTAssertEqual(state["scores"] as? [Int], [1, 1])
        XCTAssertEqual(state["phase"] as? String, "revealed")
        waitForStatus(containing: "상대가 먼저 모두 만들었습니다")
        XCTAssertEqual(element("score-opponent").label, "1")
        XCTAssertTrue(element("solution-index").label.contains("/ \(secondAnswer)"), element("solution-index").label)
        shot("16-duel-opponent-first")

        // 상대가 나가면 앱이 알려 준다
        peer.task.cancel(with: .goingAway, reason: nil)
        // 서버가 끊긴 연결을 알아채는 데 시간이 걸릴 수 있다
        waitForStatus(containing: "상대가 나가서 대결이 끝났습니다", timeout: 45)
        shot("17-duel-left")
        tap("leave")
        XCTAssertTrue(app.staticTexts["네모 몇 개"].waitForExistence(timeout: 5))
    }
}
