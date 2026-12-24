// NightNotice.swift
// 저녁의 알림 — 언제 무엇을 말할지만 정한다. 예약은 BedtimeManager 가 한다.
//   1시간 전: 어젯밤을 돌아보며 고른 약속 (없으면 한 줄 남기기)
//   30분 전:  이제 불을 끌 수 있다
//   넘긴 뒤:  소리 없이 한 번. 이미 잠든 사람은 아침에 읽게 되므로 나무라지 않는다
// 불을 끄면 뒤의 둘은 오지 않는다.

import Foundation

struct NightNotice: Equatable {
    let id: String
    let date: Date
    let title: String
    let body: String
    var isQuiet = false
    /// 이 알림에서 바로 불을 끌 수 있는가
    var canPutOut: Bool { id == Self.blowID || id == Self.overID }

    static let hourID = "bedtime-1h"
    static let blowID = TonightFire.blowNoticeID
    static let overID = TonightFire.overNoticeID
    /// 앱을 열지 않아도 1시간 전 알림이 이어지는 밤의 수. 사흘 넘게 오지 않는 사람은 더 부르지 않는다.
    static let nightsAhead = 3

    static var allIDs: [String] { (0..<nightsAhead).map(hourID(night:)) + [blowID, overID] }
    static func hourID(night: Int) -> String { night == 0 ? hourID : "\(hourID)-\(night)" }

    /// - Parameters:
    ///   - promise: 오늘 밤의 약속
    ///   - lateSeconds: 어젯밤 넘겨 탄 시간
    ///   - isOut: 오늘 밤 이미 불을 껐는가
    static func plan(bedDate: Date, now: Date, promise: String?, lateSeconds: TimeInterval, isOut: Bool,
                     calendar: Calendar = .current) -> [NightNotice] {
        let app = String(localized: "불타는 내인생 🔥")
        var notices: [NightNotice] = []
        for night in 0..<nightsAhead {
            guard let bed = calendar.date(byAdding: .day, value: night, to: bedDate) else { continue }
            let date = bed.addingTimeInterval(-3600)
            if night == 0, let promise {
                let late = lateSeconds > 0
                    ? "\n" + String(localized: "어젯밤에는 \(BurningParchmentView.durationString(lateSeconds)) 더 탔어요") : ""
                notices.append(.init(id: hourID(night: night), date: date,
                                     title: String(localized: "오늘의 약속"), body: promise + late))
            } else {
                notices.append(.init(id: hourID(night: night), date: date, title: app,
                                     body: String(localized: "잠들기 1시간 전이에요. 오늘을 한 줄 남겨 둘까요?")))
            }
        }
        if !isOut {
            notices.append(.init(id: blowID, date: bedDate.addingTimeInterval(-1800),
                                 title: String(localized: "이제 불을 끌 수 있어요"),
                                 body: String(localized: "30분 남았어요. 후 불어 끄거나, 이 알림을 길게 눌러 바로 끄세요")))
            notices.append(.init(id: overID, date: bedDate.addingTimeInterval(NightRecord.graceSeconds),
                                 title: String(localized: "아직 깨어 있나요?"),
                                 body: String(localized: "지금부터는 내일이 타요. 이미 누웠다면 그대로 주무세요, 불은 저절로 꺼져요"),
                                 isQuiet: true))
        }
        return notices.filter { $0.date > now }
    }
}
