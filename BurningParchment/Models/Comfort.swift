// Comfort.swift
// 불을 끈 사람에게 건네는 말. 잘했는지 따지지 않고, 이제 쉬어도 된다고 말한다.
// 밤마다 다른 말이 나오고, 그날 밤에는 아침까지 같은 말이 남는다.

import Foundation

enum Comfort {
    static var lines: [String] {
        [String(localized: "오늘 최선을 다했어요. 이제 쉬어도 돼요"),
         String(localized: "쉴 자격이 충분해요"),
         String(localized: "불안해하지 않아도 괜찮아요. 오늘은 여기까지예요"),
         String(localized: "다 하지 못한 하루도 온전한 하루예요"),
         String(localized: "남은 일은 내일의 나에게 맡겨요"),
         String(localized: "지금은 아무것도 하지 않아도 되는 시간이에요"),
         String(localized: "오늘 하루, 참 애썼어요")]
    }

    /// 취침 시각을 넘겨 끈 밤
    static var late: String { String(localized: "늦어도 괜찮아요. 지금 끈 것만으로 충분해요") }

    /// - Parameter night: 그 밤의 날짜 (`ParchmentFragment.nightDate`)
    static func line(for night: Date, calendar: Calendar = .current) -> String {
        let day = calendar.ordinality(of: .day, in: .era, for: night) ?? 0
        return lines[day % lines.count]
    }
}
