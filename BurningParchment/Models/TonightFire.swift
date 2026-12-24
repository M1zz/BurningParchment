// TonightFire.swift
// 앱을 열지 않고 오늘 밤의 불을 끈다. 위젯 · 실시간 현황 · 알림의 "불 끄기" 가 모두 여기로 온다.
// 어느 프로세스(앱 · 위젯)에서 불려도 같은 일을 하도록 App Group 에 바로 적는다.

import ActivityKit
import AppIntents
import Foundation
import UserNotifications
import WidgetKit

enum TonightFire {
    static let group = "group.com.burningparchment.app"
    /// 취침 30분 전부터 끌 수 있다
    static let window: TimeInterval = 1800
    static let blowNoticeID = "bedtime-30m"
    static let overNoticeID = "bedtime-over"
    /// 앱이 켜진 채로 밖에서 불이 꺼졌다 — 화면이 기록을 다시 읽는다
    static let didPutOut = Notification.Name("TonightFire.didPutOut")

    private static let outKey = "tonightFire.outBedtime"

    /// 기상 → 취침 → 다음 기상으로 이어지는 하루
    struct Day: Equatable {
        let wake: Date
        let bed: Date
        let nextWake: Date

        var night: DateInterval { DateInterval(start: bed, end: max(nextWake, bed.addingTimeInterval(1))) }

        /// 불을 끌 수 있는 때인가 — 취침 30분 전부터, 취침 뒤에는 아직 깨어 있을 만한 동안
        func canPutOut(at now: Date) -> Bool {
            now >= bed.addingTimeInterval(-TonightFire.window)
                && now < min(bed.addingTimeInterval(NightRecord.awakeWindow), nextWake)
        }

        func progress(at now: Date) -> Double {
            min(max(now.timeIntervalSince(wake) / max(bed.timeIntervalSince(wake), 1), 0), 1)
        }
    }

    /// 지금 지나고 있는 하루. 새벽 1시에 자는 사람의 자정 무렵은 아직 어제의 하루다.
    static func day(at now: Date, defaults: UserDefaults? = UserDefaults(suiteName: group),
                    calendar cal: Calendar = .current) -> Day? {
        func value(_ key: String, _ fallback: Int) -> Int { defaults?.object(forKey: key) as? Int ?? fallback }
        func time(_ day: Date, _ hour: Int, _ minute: Int) -> Date? {
            var c = cal.dateComponents([.year, .month, .day], from: day)
            c.hour = hour; c.minute = minute; c.second = 0
            return cal.date(from: c)
        }
        let wakeH = value("wakeHour", 7), wakeM = value("wakeMinute", 0)
        guard var wake = time(now, wakeH, wakeM) else { return nil }
        if now < wake {
            guard let yesterday = cal.date(byAdding: .day, value: -1, to: wake) else { return nil }
            wake = yesterday
        }
        guard var bed = time(wake, value("bedtimeHour", 23), value("bedtimeMinute", 0)),
              let nextWake = cal.date(byAdding: .day, value: 1, to: wake) else { return nil }
        if bed <= wake { bed = cal.date(byAdding: .day, value: 1, to: bed) ?? bed }
        return Day(wake: wake, bed: bed, nextWake: nextWake)
    }

    static func isOut(bed: Date) -> Bool {
        UserDefaults(suiteName: group)?.double(forKey: outKey) == bed.timeIntervalSince1970
    }

    /// 불이 꺼졌다 — 오늘 밤에는 더 부르지 않고, 위젯과 실시간 현황도 꺼진 모습으로 바꾼다.
    /// 앱에서 불어 껐을 때도 여기로 온다.
    static func markOut(bed: Date) async {
        UserDefaults(suiteName: group)?.set(bed.timeIntervalSince1970, forKey: outKey)
        let notices = UNUserNotificationCenter.current()
        notices.removePendingNotificationRequests(withIdentifiers: [blowNoticeID, overNoticeID])
        notices.removeDeliveredNotifications(withIdentifiers: [blowNoticeID, overNoticeID])
        WidgetCenter.shared.reloadAllTimelines()
        for activity in Activity<BedtimeActivityAttributes>.activities {
            var state = activity.content.state
            state.isOut = true
            await activity.end(ActivityContent(state: state, staleDate: nil),
                               dismissalPolicy: .after(Date().addingTimeInterval(60)))
        }
    }

    /// 단추를 눌러 끈다. 끌 수 있는 때가 아니면 아무것도 남기지 않는다.
    @discardableResult
    static func putOut(at now: Date = Date()) async -> Bool {
        guard let day = day(at: now), day.canPutOut(at: now), !isOut(bed: day.bed) else { return false }
        record(day, at: now)
        await markOut(bed: day.bed)
        await MainActor.run { NotificationCenter.default.post(name: didPutOut, object: nil) }
        return true
    }

    /// 앱에서 불어 껐을 때와 같은 것을 남긴다 — 취침 전이면 조각 하나, 뒤면 내일의 양피지가 멈춘 자리
    static func record(_ day: Day, at now: Date) {
        if now < day.bed {
            let fragments = FragmentManager()
            guard fragments.fragment(forBedtime: day.bed) == nil else { return }
            fragments.add(ParchmentFragment(bedtimeDate: day.bed, extinguishedAt: now, burnProgress: day.progress(at: now),
                                            remainingSeconds: day.bed.timeIntervalSince(now), edgePhase: .random(in: 0...100)))
        } else {
            NightManager().markExtinguished(in: day.night, at: now)
        }
    }
}

/// 위젯과 실시간 현황의 단추. LiveActivityIntent 라 시스템이 앱 쪽에서 돌려 준다.
struct PutOutFireIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "불 끄기"

    func perform() async throws -> some IntentResult {
        await TonightFire.putOut()
        return .result()
    }
}
