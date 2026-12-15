import Foundation

/// 혼자 풀기 기록 — 난이도별로 UserDefaults에 저장
enum Stats {
    struct Record: Equatable {
        var played = 0
        var solved = 0
        /// 지금 이어지고 있는 연속 정답
        var streak = 0
        var bestStreak = 0
    }

    private static func key(_ level: Level, _ kind: String) -> String {
        "solo.\(level.rawValue).\(kind)"
    }

    static func record(for level: Level) -> Record {
        let defaults = UserDefaults.standard
        return Record(
            played: defaults.integer(forKey: key(level, "played")),
            solved: defaults.integer(forKey: key(level, "solved")),
            streak: defaults.integer(forKey: key(level, "streak")),
            bestStreak: defaults.integer(forKey: key(level, "best"))
        )
    }

    static func add(correct: Bool, level: Level) {
        var record = record(for: level)
        record.played += 1
        if correct {
            record.solved += 1
            record.streak += 1
            record.bestStreak = max(record.bestStreak, record.streak)
        } else {
            record.streak = 0
        }
        let defaults = UserDefaults.standard
        defaults.set(record.played, forKey: key(level, "played"))
        defaults.set(record.solved, forKey: key(level, "solved"))
        defaults.set(record.streak, forKey: key(level, "streak"))
        defaults.set(record.bestStreak, forKey: key(level, "best"))
    }
}

/// 문제의 씨앗. UI 테스트는 `-uiTestSeed 42`로 문제를 고정한다
enum Seeds {
    static func make(problem number: Int) -> UInt64 {
        let fixed = UserDefaults.standard.integer(forKey: "uiTestSeed")
        if fixed > 0 { return UInt64(fixed + number - 1) }
        // 릴레이 서버가 JSON 숫자로 옮기므로 32비트 안에서 뽑는다
        return UInt64(UInt32.random(in: 1...UInt32.max))
    }
}

extension Stats {
    private static func timeKey(_ level: Level) -> String { "solo.\(level.rawValue).bestTime" }

    /// 난이도별 가장 빨리 다 만든 시간(초). 없으면 nil
    static func bestTime(for level: Level) -> Double? {
        let value = UserDefaults.standard.double(forKey: timeKey(level))
        return value > 0 ? value : nil
    }

    /// 다 만든 시간을 기록한다. 최고 기록이면 true
    @discardableResult
    static func addTime(_ seconds: Double, level: Level) -> Bool {
        if let best = bestTime(for: level), best <= seconds { return false }
        UserDefaults.standard.set(seconds, forKey: timeKey(level))
        return true
    }
}

/// 오늘의 문제: 날마다 모두에게 같은 문제 하나 (보통 난이도)
enum Daily {
    static let level: Level = .normal

    struct Result: Equatable {
        var solved: Bool
        var seconds: Double
    }

    private static var formatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "yyyyMMdd"
        return formatter
    }

    /// 날짜 열쇠, 예: 20261215
    static func key(for date: Date = Date()) -> String {
        formatter.string(from: date)
    }

    static func previousKey(_ key: String) -> String {
        guard let date = formatter.date(from: key),
              let before = Calendar(identifier: .gregorian).date(byAdding: .day, value: -1, to: date) else { return "" }
        return formatter.string(from: before)
    }

    /// 날짜에서 뽑는 씨앗. 같은 날이면 어느 기기에서나 같다
    static func seed(for key: String) -> UInt64 {
        let fixed = UserDefaults.standard.integer(forKey: "uiTestSeed")
        if fixed > 0 { return UInt64(fixed) }
        var x = UInt64(key) ?? 1
        x = (x ^ 0x5DEE_CE66) &* 0x9E37_79B9_7F4A_7C15
        x ^= x >> 31
        return x % UInt64(UInt32.max) + 1
    }

    static func result(for key: String) -> Result? {
        let defaults = UserDefaults.standard
        let state = defaults.integer(forKey: "daily.\(key).state")
        guard state > 0 else { return nil }
        return Result(solved: state == 1, seconds: defaults.double(forKey: "daily.\(key).time"))
    }

    static func save(_ result: Result, for key: String) {
        let defaults = UserDefaults.standard
        guard self.result(for: key) == nil else { return }
        defaults.set(result.solved ? 1 : 2, forKey: "daily.\(key).state")
        defaults.set(result.seconds, forKey: "daily.\(key).time")
        if result.solved {
            let last = defaults.string(forKey: "daily.lastSolved")
            let streak = last == previousKey(key) ? defaults.integer(forKey: "daily.streak") + 1 : 1
            defaults.set(streak, forKey: "daily.streak")
            defaults.set(key, forKey: "daily.lastSolved")
            defaults.set(max(streak, defaults.integer(forKey: "daily.bestStreak")), forKey: "daily.bestStreak")
        } else {
            defaults.set(0, forKey: "daily.streak")
        }
    }

    /// 지금 이어지는 연속 일수. 어제나 오늘 풀지 않았으면 끊긴 것이다
    static func streak(today: String = key()) -> Int {
        let defaults = UserDefaults.standard
        let last = defaults.string(forKey: "daily.lastSolved")
        guard last == today || last == previousKey(today) else { return 0 }
        return defaults.integer(forKey: "daily.streak")
    }
}
