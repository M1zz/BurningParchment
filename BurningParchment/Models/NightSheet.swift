// NightSheet.swift
// 이어 붙인 밤 — 한 달을 요일에 맞춘 칸으로 나누고, 칸마다 그날 밤이 어땠는지를 정한다.

import Foundation

struct NightSheet: Equatable {
    /// 값은 NightSheet.metal 의 상수와 같다
    enum Cell: Int {
        /// 이 달이 아니거나, 첫 조각을 남기기 전의 날
        case outside = 0
        /// 아직 오지 않았거나, 어땠는지 모르는 밤 — 태우지 않고 비워 둔다
        case blank = 1
        /// 정한 시각을 넘겨 탔다고 답한 밤 — 그을린 구멍
        case late = 2
        case kept = 3
        case tonight = 4
        /// 제시간에 잠들어 저절로 꺼진 밤
        case smoked = 5
    }

    static let columns = 7

    /// 그 달 1일 0시
    let month: Date
    let dayCount: Int
    /// 1일 앞의 빈 칸 수
    let lead: Int
    let cells: [Cell]
    /// 오른쪽부터 읽는 언어에서는 한 주가 오른쪽에서 시작한다
    let mirrored: Bool
    /// 날(1부터) → 그날 밤의 조각
    let fragments: [Int: ParchmentFragment]
    /// 날 → 정한 시각을 넘겨 탄 밤 (아침에 답한 것만)
    let late: [Int: NightRecord]
    /// 처음 남긴 밤 — 이보다 앞으로는 넘기지 않는다
    let first: Date?

    var rows: Int { cells.count / Self.columns }
    var keptCount: Int { fragments.count }
    var lateSeconds: TimeInterval { late.values.reduce(0) { $0 + $1.charredSeconds } }

    /// - Parameter tonight: 오늘 밤이 속한 날 (새벽 1시 취침이면 전날)
    init(month date: Date, fragments all: [ParchmentFragment], nights: [NightRecord] = [], tonight: Date,
         mirrored: Bool = false, calendar: Calendar = .current) {
        self.mirrored = mirrored
        let month = calendar.dateInterval(of: .month, for: date)?.start ?? calendar.startOfDay(for: date)
        self.month = month
        dayCount = calendar.range(of: .day, in: .month, for: month)?.count ?? 30
        lead = (calendar.component(.weekday, from: month) - calendar.firstWeekday + 7) % 7

        var byDay: [Int: ParchmentFragment] = [:]
        for f in all where calendar.isDate(f.nightDate, equalTo: month, toGranularity: .month) {
            byDay[calendar.component(.day, from: f.nightDate)] = f
        }
        fragments = byDay

        var late: [Int: NightRecord] = [:]
        for n in nights where n.charredSeconds > 0 && calendar.isDate(n.nightDate, equalTo: month, toGranularity: .month) {
            let day = calendar.component(.day, from: n.nightDate)
            if byDay[day] == nil { late[day] = n }
        }
        self.late = late

        let first = (all.map(\.nightDate) + nights.map(\.nightDate)).min()
        self.first = first
        let today = calendar.startOfDay(for: tonight)
        var cells = [Cell](repeating: .outside, count: ((lead + dayCount + 6) / 7) * 7)
        for day in 1...dayCount {
            guard let night = calendar.date(byAdding: .day, value: day - 1, to: month) else { continue }
            cells[Self.index(of: day, lead: lead, mirrored: mirrored)] =
                Self.cell(night, fragment: byDay[day], isLate: late[day] != nil, today: today, first: first)
        }
        self.cells = cells
    }

    static func cell(_ night: Date, fragment: ParchmentFragment?, isLate: Bool, today: Date, first: Date?) -> Cell {
        if let fragment { return fragment.isFellAsleep ? .smoked : .kept }
        if isLate { return .late }
        if night == today { return .tonight }
        return night > today || first.map { night > $0 } == true ? .blank : .outside
    }

    func index(of day: Int) -> Int { Self.index(of: day, lead: lead, mirrored: mirrored) }

    func cell(of day: Int) -> Cell { cells[index(of: day)] }

    func date(of day: Int, calendar: Calendar = .current) -> Date {
        calendar.date(byAdding: .day, value: day - 1, to: month) ?? month
    }

    private static func index(of day: Int, lead: Int, mirrored: Bool) -> Int {
        let i = lead + day - 1
        return mirrored ? i / columns * columns + (columns - 1 - i % columns) : i
    }
}

// MARK: - 요즘 어떤가

/// 최근 이레 — 첫 화면의 조각 띠와 "잘 하고 있나" 에 답하는 한 줄.
/// 못한 밤은 세지 않는다. 지킨 밤과 나아진 것만 말한다.
struct NightWeek: Equatable {
    static let length = 7

    /// 오늘 밤으로 끝나는 이레 (오래된 밤부터)
    let nights: [Date]
    let cells: [NightSheet.Cell]
    /// 지난 이레에 지킨 밤. 오늘 밤은 불을 껐을 때만 들어간다.
    let kept: Int
    /// 그 전 이레에 지킨 밤. 그때 아직 쓰지 않았으면 nil
    let previous: Int?
    /// 처음 남긴 밤부터 이레가 지났는가
    let isFull: Bool
    /// 잇달아 지킨 밤
    let streak: Int
    /// 지난달 1일부터 같은 날까지보다 이 달에 더 지킨 밤. 지난달을 다 쓰지 않았으면 nil
    let monthGain: Int?

    init?(fragments: [ParchmentFragment], nights records: [NightRecord], tonight: Date, calendar: Calendar = .current) {
        guard let first = (fragments.map(\.nightDate) + records.map(\.nightDate)).min() else { return nil }
        let today = calendar.startOfDay(for: tonight)
        func ago(_ n: Int, from date: Date) -> Date { calendar.date(byAdding: .day, value: -n, to: date) ?? date }

        let byNight = Dictionary(fragments.map { ($0.nightDate, $0) }, uniquingKeysWith: { a, _ in a })
        let late = Set(records.filter { $0.charredSeconds > 0 }.map(\.nightDate))
        nights = (0..<Self.length).reversed().map { ago($0, from: today) }
        cells = nights.map {
            NightSheet.cell($0, fragment: byNight[$0], isLate: late.contains($0), today: today, first: first)
        }

        let last = byNight[today] == nil ? ago(1, from: today) : today
        func count(_ range: Range<Int>) -> Int { range.filter { byNight[ago($0, from: last)] != nil }.count }
        kept = count(0..<Self.length)
        isFull = first <= ago(Self.length - 1, from: last)
        previous = first <= ago(Self.length * 2 - 1, from: last) ? count(Self.length..<Self.length * 2) : nil

        var streak = 0
        while byNight[ago(streak, from: last)] != nil { streak += 1 }
        self.streak = streak

        if let month = calendar.dateInterval(of: .month, for: last)?.start,
           let before = calendar.date(byAdding: .month, value: -1, to: month), first <= before,
           let same = calendar.date(byAdding: .month, value: -1, to: last) {
            func total(_ a: Date, _ b: Date) -> Int { byNight.keys.filter { $0 >= a && $0 <= b }.count }
            monthGain = total(month, last) - total(before, same)
        } else {
            monthGain = nil
        }
    }

    /// 불을 끄기 전, 오늘 밤 자리를 채우고 싶게 하는 한 줄
    var invitation: String {
        streak >= 2 ? String(localized: "오늘 밤까지 붙이면 \(streak + 1)일째예요")
                    : String(localized: "불을 끄면 오늘 밤 조각이 여기 붙어요")
    }

    /// 불을 끈 뒤 — 끄기 전에 "4일째예요" 라고 했으면 그 말로 답한다
    var arrival: String { streak >= 3 ? streakLine : message }

    private var streakLine: String { String(localized: "\(streak)일째 이어 붙이는 중이에요") }

    /// 가장 힘이 되는 한 줄
    var message: String {
        if let previous, kept > previous { return String(localized: "그 전 7일보다 \(kept - previous)번 더 지켰어요") }
        if streak >= 3, streak >= kept { return streakLine }
        if kept == 0 { return String(localized: "오늘 밤 한 조각부터 다시 시작해요") }
        return isFull ? String(localized: "최근 7일 중 \(kept)번 지켰어요") : String(localized: "지금까지 \(kept)번 지켰어요")
    }
}
