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
