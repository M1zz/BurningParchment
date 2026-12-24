// SleepMotion.swift
// 잠든 시각을 폰의 움직임으로 짐작한다. 아이폰이 스스로 며칠 치 적어 두는 활동 기록을 아침에 읽을 뿐이라
// 밤새 앱을 켜 둘 필요가 없고, 읽은 것은 저장하거나 기기 밖으로 보내지 않는다.
//
// 아는 것은 "폰이 멈춘 때" 뿐이다. 폰을 세워 두고 영상을 보다 잠들면 이르게 짐작한다 —
// 그래서 아침 질문을 채워 두기만 하고, 확정은 늘 사용자가 한다.

import CoreMotion
import Foundation

enum SleepMotion {
    struct Sample: Equatable {
        let start: Date
        let isStill: Bool
    }

    /// 이만큼 이어서 가만히 있었으면 잠든 것으로 본다
    static let stillEnough: TimeInterval = 90 * 60

    #if DEBUG
    /// -demoSleepGuess <분> : 취침에서 그만큼 지나 잠든 것으로 짐작한다. ask 면 권한을 묻기 전 모습. 시뮬레이터에는 활동 기록이 없다.
    private static var demo: String? { UserDefaults.standard.string(forKey: "demoSleepGuess") }
    #endif

    static var isAvailable: Bool {
        #if DEBUG
        if demo != nil { return true }
        #endif
        return CMMotionActivityManager.isActivityAvailable()
    }
    /// 아직 묻지 않았다 — 사용자가 누를 때만 묻는다
    static var canAsk: Bool {
        #if DEBUG
        if let demo { return demo == "ask" }
        #endif
        return isAvailable && CMMotionActivityManager.authorizationStatus() == .notDetermined
    }
    static var isAuthorized: Bool {
        #if DEBUG
        if let demo { return demo != "ask" }
        #endif
        return isAvailable && CMMotionActivityManager.authorizationStatus() == .authorized
    }

    /// 그 밤에 잠든 것 같은 시각. 부르면 처음 한 번은 권한을 묻는다.
    static func sleepOnset(in night: DateInterval, now: Date = Date()) async -> Date? {
        guard isAvailable else { return nil }
        #if DEBUG
        if let demo { return Double(demo).map { night.start.addingTimeInterval($0 * 60) } }
        #endif
        let end = min(night.end, now)
        let from = night.start.addingTimeInterval(-3 * 3600)
        guard end > from else { return nil }
        let manager = CMMotionActivityManager()
        let samples: [Sample] = await withCheckedContinuation { done in
            manager.queryActivityStarting(from: from, to: end, to: OperationQueue()) { activities, _ in
                done.resume(returning: (activities ?? []).map { Sample(start: $0.startDate, isStill: $0.stationary) })
            }
        }
        return onset(samples: samples, night: night, end: end)
    }

    /// 밤에 처음으로 오래 가만히 있기 시작한 때. 초저녁에 책상에 두었던 것은 밤까지 이어지지 않았으면 세지 않는다.
    static func onset(samples: [Sample], night: DateInterval, end: Date) -> Date? {
        var stillSince: Date?
        func slept(until: Date) -> Date? {
            guard let since = stillSince,
                  until.timeIntervalSince(max(since, night.start)) >= stillEnough else { return nil }
            return since
        }
        for sample in samples.sorted(by: { $0.start < $1.start }) {
            if sample.isStill {
                stillSince = stillSince ?? sample.start
            } else {
                if let since = slept(until: sample.start) { return since }
                stillSince = nil
            }
        }
        return slept(until: end)
    }
}
