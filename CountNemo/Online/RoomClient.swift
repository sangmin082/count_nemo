import Foundation

/// 2인용 온라인 대전 클라이언트.
/// 릴레이 서버와 WebSocket(JSON)으로 통신한다. 방을 만들면 6자리 방코드를 받고,
/// 상대가 코드로 입장하면 대결이 시작된다. 서버는 내용을 해석하지 않고 상대에게 그대로 전달만 한다.
///
/// 버저는 누가 먼저 눌렀는지 한 곳에서 정해야 하므로 방장(방을 만든 쪽)이 대결을 굴린다.
/// 방장은 상태가 바뀔 때마다 `Duel`을 통째로 보내고, 참가자는 하고 싶은 일(버저·답·준비)만 보낸다.
@MainActor
final class RoomClient: ObservableObject {
    enum ConnectionState: Equatable {
        case idle
        case connecting
        /// 방 생성 완료 — 상대 입장 대기 중
        case waitingForOpponent(code: String)
        /// 매칭 완료 — 내 번호. 방장이 0, 참가자가 1
        case matched(me: Int)
        case opponentLeft
        case failed(Failure)
    }

    enum Failure: Equatable {
        case cannotConnect
        case disconnected
        case roomNotFound
        case roomFull
        case server(String)
    }

    /// 상대가 보낸 메시지
    enum RemoteEvent: Equatable {
        /// 방장 → 참가자: 대결의 현재 상태
        case state(Duel)
        /// 참가자 → 방장
        case buzz
        case answer(Int)
        case ready
    }

    @Published private(set) var state: ConnectionState = .idle
    /// 참가자: 대결 화면이 뜨기 전에 도착한 첫 상태
    @Published private(set) var initialDuel: Duel?
    /// 상대의 메시지가 도착하면 호출된다
    var onRemoteEvent: ((RemoteEvent) -> Void)?
    /// 상대가 방을 나가거나 연결이 끊기면 호출된다
    var onOpponentLeft: (() -> Void)?

    private let serverURL: URL
    private var task: URLSessionWebSocketTask?
    private var myIndex: Int?

    init(serverURL: URL = OnlineConfig.serverURL) {
        self.serverURL = serverURL
    }

    // MARK: 서버 프로토콜 메시지

    /// 서버가 해석하지 않고 상대에게 그대로 전달하는 내용
    private struct Payload: Codable {
        var state: Duel?
        var buzz: Bool?
        var answer: Int?
        var ready: Bool?
    }

    private struct ServerMessage: Decodable {
        let type: String
        let code: String?
        let player: Int?
        let move: Payload?
        let message: String?
        let reason: String?
    }

    private struct ClientMessage: Encodable {
        let type: String
        var game: String? = nil
        var code: String? = nil
        var move: Payload? = nil
    }

    // MARK: 연결

    func createRoom() {
        connect { [weak self] in
            await self?.send(ClientMessage(type: "create", game: OnlineConfig.gameID))
        }
    }

    func joinRoom(code: String) {
        let normalized = code.uppercased().trimmingCharacters(in: .whitespacesAndNewlines)
        connect { [weak self] in
            await self?.send(ClientMessage(type: "join", game: OnlineConfig.gameID, code: normalized))
        }
    }

    func sendState(_ duel: Duel) { sendMove(Payload(state: duel)) }
    func sendBuzz() { sendMove(Payload(buzz: true)) }
    func sendAnswer(_ value: Int) { sendMove(Payload(answer: value)) }
    func sendReady() { sendMove(Payload(ready: true)) }

    private func sendMove(_ payload: Payload) {
        Task { await send(ClientMessage(type: "move", move: payload)) }
    }

    func close() {
        task?.cancel(with: .goingAway, reason: nil)
        task = nil
        myIndex = nil
        initialDuel = nil
        state = .idle
    }

    private func connect(then onOpen: @escaping () async -> Void) {
        close()
        state = .connecting
        let task = URLSession.shared.webSocketTask(with: serverURL)
        self.task = task
        task.resume()
        Task {
            await onOpen()
            await receiveLoop(task)
        }
    }

    // MARK: 수신

    private func receiveLoop(_ task: URLSessionWebSocketTask) async {
        while self.task === task {
            do {
                let message = try await task.receive()
                let data: Data
                switch message {
                case .string(let text): data = Data(text.utf8)
                case .data(let bytes): data = bytes
                @unknown default: continue
                }
                guard let decoded = try? JSONDecoder().decode(ServerMessage.self, from: data) else { continue }
                handle(decoded)
            } catch {
                guard self.task === task else { return }
                switch state {
                case .matched:
                    state = .opponentLeft
                    onOpponentLeft?()
                case .waitingForOpponent:
                    state = .failed(.disconnected)
                case .connecting:
                    state = .failed(.cannotConnect)
                default:
                    break
                }
                self.task = nil
                return
            }
        }
    }

    private func handle(_ msg: ServerMessage) {
        switch msg.type {
        case "room":
            myIndex = msg.player
            if let code = msg.code { state = .waitingForOpponent(code: code) }
        case "joined":
            myIndex = msg.player
        case "start":
            guard let myIndex else { return }
            state = .matched(me: myIndex)
        case "move":
            guard let move = msg.move else { return }
            let event: RemoteEvent
            if let duel = move.state {
                event = .state(duel)
            } else if move.buzz == true {
                event = .buzz
            } else if let answer = move.answer {
                event = .answer(answer)
            } else if move.ready == true {
                event = .ready
            } else {
                return
            }
            if let onRemoteEvent {
                onRemoteEvent(event)
            } else if case .state(let duel) = event {
                initialDuel = duel
            }
        case "left":
            state = .opponentLeft
            onOpponentLeft?()
        case "error":
            switch msg.reason {
            case "room_not_found": state = .failed(.roomNotFound)
            case "room_full": state = .failed(.roomFull)
            default: state = .failed(.server(msg.message ?? msg.reason ?? ""))
            }
        default:
            break
        }
    }

    private func send(_ message: ClientMessage) async {
        guard let task else { return }
        do {
            let data = try JSONEncoder().encode(message)
            try await task.send(.string(String(decoding: data, as: UTF8.self)))
        } catch {
            if self.task === task, case .connecting = state { state = .failed(.cannotConnect) }
        }
    }
}
