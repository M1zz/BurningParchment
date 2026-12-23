// LifeSpan.swift
// 태어난 날과 기대 수명 — 얼마나 탔고 얼마나 남았는지. 남은 시간 페이지와 남은 인생 위젯이 같은 셈을 쓴다.
// 위젯 확장에도 이 파일이 들어간다(project.yml).

import Foundation

struct LifeSpan: Codable, Equatable {
    let birthday: Date
    let expectancy: Int

    func end(calendar: Calendar = .current) -> Date {
        calendar.date(byAdding: .year, value: expectancy, to: birthday) ?? birthday
    }

    /// 0(태어난 날) ~ 1(기대 수명)
    func progress(at now: Date, calendar: Calendar = .current) -> Double {
        let total = end(calendar: calendar).timeIntervalSince(birthday)
        guard total > 0 else { return 1 }
        return min(1, max(0, now.timeIntervalSince(birthday) / total))
    }

    func burnedPercent(at now: Date, calendar: Calendar = .current) -> Int {
        Int((progress(at: now, calendar: calendar) * 100).rounded())
    }

    /// "52년 11개월". 한 달이 안 남으면 날로 센다. 단위 낱말과 복수형은 시스템이 언어에 맞춘다.
    func remainingText(at now: Date, style: DateComponentsFormatter.UnitsStyle, calendar: Calendar = .current) -> String {
        let end = end(calendar: calendar)
        let underAMonth = (calendar.dateComponents([.month], from: now, to: end).month ?? 0) < 1
        let formatter = DateComponentsFormatter()
        formatter.calendar = calendar
        formatter.unitsStyle = style
        formatter.allowedUnits = underAMonth ? [.day] : [.year, .month]
        return formatter.string(from: now, to: max(now, end)) ?? ""
    }
}

/// 앱이 적고 위젯이 읽는 것. 나이는 앱의 설정에, 요금제는 StoreKit 에 있어 위젯이 직접 볼 수 없다.
struct LifeWidgetData: Codable, Equatable {
    /// 아직 나이를 넣지 않았으면 nil
    var span: LifeSpan?
    var isPro: Bool

    static let widgetKind = "LifeWidget"

    /// 위젯을 눌렀을 때 앱이 여는 곳 — 링크의 host 로 쓴다
    enum Link: String, Identifiable {
        /// 나이 넣기
        case input = "life"
        /// Pro 가 골라진 요금제. Plus 로는 열리지 않으므로 공용 paywall 링크를 쓰지 않는다.
        case plans = "life-plans"

        var id: String { rawValue }
        var url: URL? { URL(string: "com.burningparchment.app://\(rawValue)") }

        init?(_ url: URL) { self.init(rawValue: url.host?.lowercased() ?? "") }
    }

    private static let key = "shared_lifeWidget"
    private static let shared = UserDefaults(suiteName: "group.com.burningparchment.app")

    static func load(from defaults: UserDefaults? = shared) -> LifeWidgetData {
        defaults?.data(forKey: key).flatMap { try? JSONDecoder().decode(Self.self, from: $0) }
            ?? LifeWidgetData(span: nil, isPro: false)
    }

    func save(to defaults: UserDefaults? = shared) {
        defaults?.set(try? JSONEncoder().encode(self), forKey: Self.key)
    }
}
