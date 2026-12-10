import SwiftUI

/// 온라인 대결의 화면 진행.
/// 방장(0번)은 `Duel`을 직접 굴려 바뀔 때마다 상대에게 보내고, 참가자(1번)는 받은 상태를 그대로 보여 준다.
/// 네모를 만드는 일(`Hunt`)은 각자 자기 기기에서 한다.
@MainActor
final class DuelModel: ObservableObject {
    /// 내 번호 (방장 0, 참가자 1)
    let me: Int
    @Published private(set) var duel: Duel
    @Published private(set) var hunt: Hunt
    /// 방금 만든 네모의 판정
    @Published private(set) var lastMark: Hunt.Mark?
    /// 상대가 나갔거나 연결이 끊겼다
    @Published private(set) var opponentLeft = false
    /// 끌고 있는 네모
    @Published var selection: Rect?
    @Published var reviewIndex = 0

    private let client: RoomClient
    private var ticker: Task<Void, Never>?

    /// 방장: 새 대결을 시작한다
    convenience init(hosting level: Level, client: RoomClient) {
        self.init(me: 0, duel: Duel(level: level, seed: Seeds.make(problem: 1)), client: client)
        client.sendState(duel)
    }

    /// 참가자: 방장이 보낸 첫 상태로 시작한다
    convenience init(joining duel: Duel, client: RoomClient) {
        self.init(me: 1, duel: duel, client: client)
    }

    private init(me: Int, duel: Duel, client: RoomClient) {
        self.me = me
        self.duel = duel
        self.client = client
        hunt = Hunt(puzzle: duel.puzzle)
        client.onRemoteEvent = { [weak self] in self?.handleRemote($0) }
        client.onOpponentLeft = { [weak self] in self?.opponentLeft = true }
        startClock()
    }

    deinit {
        ticker?.cancel()
    }

    // MARK: - 상태 읽기

    var opponent: Int { 1 - me }
    private var isHost: Bool { me == 0 }

    var puzzle: Puzzle { hunt.puzzle }
    /// 네모를 만들고 '없음'을 누를 수 있는가
    var canPlay: Bool { !opponentLeft && duel.canPlay(me) }
    var isProblemOver: Bool { duel.phase == .revealed || duel.phase == .finished }

    /// 끝난 뒤 넘겨 볼 네모: 놓친 것이 있으면 놓친 것만, 없으면 전부
    var review: [Rect] {
        let missed = hunt.missed
        return missed.isEmpty ? hunt.solutions : missed
    }

    /// 정답 공개 중에 판에 강조할 네모
    var highlight: Rect? {
        guard isProblemOver, review.indices.contains(reviewIndex) else { return nil }
        return review[reviewIndex]
    }

    // MARK: - 내 입력

    func make(_ rect: Rect) {
        guard canPlay else { return }
        let mark = hunt.mark(rect)
        lastMark = mark
        guard mark == .found else { return Haptics.tap() }
        Haptics.place()
        let count = hunt.found.count
        if isHost {
            update { $0.setFound(0, count: count) }
        } else {
            client.sendCount(count)
        }
    }

    /// '없음' — 더 만들 네모가 없다
    func claimNone() {
        guard canPlay else { return }
        let count = hunt.found.count
        if isHost {
            update { $0.claimNone(0, count: count) }
        } else {
            client.sendNone(count)
        }
    }

    /// 다음 문제(판이 끝났으면 새 판)로 넘어갈 준비
    func ready() {
        guard isProblemOver, !opponentLeft, !duel.ready[me] else { return }
        if isHost {
            markReady(0)
        } else {
            client.sendReady()
        }
    }

    // MARK: - 온라인

    private func handleRemote(_ event: RoomClient.RemoteEvent) {
        guard !opponentLeft else { return }
        switch event {
        case .state(let newDuel):
            if !isHost { apply(newDuel) }
        case .count(let count):
            if isHost { update { $0.setFound(1, count: count) } }
        case .claim(let count):
            if isHost { update { $0.claimNone(1, count: count) } }
        case .ready:
            if isHost { markReady(1) }
        }
    }

    /// 참가자: 화면이 뜨기 전에 도착해 로비가 대신 받은 상태
    func receive(_ newDuel: Duel) {
        if !isHost { apply(newDuel) }
    }

    /// 방장: 상태를 바꾸고, 바뀌었으면 상대에게 알린다
    private func update(_ change: (inout Duel) -> Bool) {
        var next = duel
        guard change(&next) else { return }
        apply(next)
        client.sendState(next)
    }

    private func markReady(_ player: Int) {
        update { duel in
            guard duel.phase == .revealed || duel.phase == .finished, !duel.ready[player] else { return false }
            if duel.setReady(player) {
                duel.advance(seed: Seeds.make(problem: duel.phase == .finished ? 1 : duel.number + 1))
            }
            return true
        }
    }

    /// 새 상태를 화면에 반영한다
    private func apply(_ next: Duel) {
        let previous = duel
        duel = next
        if next.seed != previous.seed || next.level != previous.level {
            hunt = Hunt(puzzle: next.puzzle)
            lastMark = nil
            selection = nil
            reviewIndex = 0
        }
        if next.phase != .thinking { selection = nil }
        if let attempt = next.lastAttempt, attempt != previous.lastAttempt {
            if attempt.correct == (attempt.player == me) { Haptics.success() } else { Haptics.failure() }
        } else if next.outcome == .timeUp, previous.outcome == nil {
            Haptics.failure()
        }
    }

    // MARK: - 시계

    private func startClock() {
        ticker?.cancel()
        ticker = Task { [weak self] in
            var last = Date()
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 100_000_000)
                guard !Task.isCancelled, let self else { return }
                let now = Date()
                self.tick(now.timeIntervalSince(last))
                last = now
            }
        }
    }

    private func tick(_ seconds: Double) {
        guard !opponentLeft, !isProblemOver else { return }
        if isHost {
            var next = duel
            if next.tick(seconds) {
                apply(next)
                client.sendState(next)
            } else {
                duel = next
            }
        } else {
            duel.coast(seconds)
        }
    }
}
