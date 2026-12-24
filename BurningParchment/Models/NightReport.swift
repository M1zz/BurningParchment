// NightReport.swift
// 넘겨 탄 밤에서 되풀이되는 것 — 무엇이 자주 걸렸고, 어떤 약속이 실제로 통했나.
// 답한 밤만 센다. 어땠는지 모르는 밤은 지킨 것으로도 못 지킨 것으로도 치지 않는다.

import Foundation

struct NightReport: Equatable {
    struct Snag: Equatable, Identifiable {
        let snag: NightSnag
        let count: Int
        var id: NightSnag { snag }
    }

    struct Promise: Equatable, Identifiable {
        let text: String
        /// 약속한 날 밤이 어땠는지 아는 횟수
        let tried: Int
        let kept: Int
        var id: String { text }
        /// 두어 번으로 통했다고 말하지 않는다
        var isTelling: Bool { tried >= 3 }
        var rate: Double { tried == 0 ? 0 : Double(kept) / Double(tried) }
    }

    /// 이만큼 답해야 내 이야기를 할 수 있다
    static let needed = 7

    let snags: [Snag]
    /// 통한 것부터. 아직 몇 번 안 해 본 것은 뒤로.
    let promises: [Promise]

    var total: Int { snags.reduce(0) { $0 + $1.count } }
    var isReady: Bool { total >= Self.needed }

    init(snags: [Snag], promises: [Promise]) {
        self.snags = snags
        self.promises = promises
    }

    init(records: [NightRecord], excuses: [BedtimeExcuse], fragments: [ParchmentFragment], calendar: Calendar = .current) {
        let late = Set(records.filter { $0.charredSeconds > 0 }.map(\.nightDate))
        let kept = Set(fragments.map(\.nightDate))
        let answered = excuses.filter { late.contains(calendar.startOfDay(for: $0.date)) }

        let counts = Dictionary(answered.compactMap(\.snag).map { ($0, 1) }, uniquingKeysWith: +)
        snags = NightSnag.allCases.compactMap { s in counts[s].map { Snag(snag: s, count: $0) } }
            .sorted { $0.count > $1.count }

        // 약속은 다음 날 밤의 것이다
        var results: [String: (tried: Int, kept: Int)] = [:]
        for excuse in answered where !excuse.nextAction.isEmpty {
            guard let next = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: excuse.date)) else { continue }
            var r = results[excuse.nextAction] ?? (0, 0)
            if kept.contains(next) { r = (r.tried + 1, r.kept + 1) } else if late.contains(next) { r.tried += 1 }
            results[excuse.nextAction] = r
        }
        promises = results.map { Promise(text: $0.key, tried: $0.value.tried, kept: $0.value.kept) }
            .sorted { a, b in
                if a.isTelling != b.isTelling { return a.isTelling }
                if a.rate != b.rate { return a.rate > b.rate }
                return a.tried == b.tried ? a.text < b.text : a.tried > b.tried
            }
    }

    /// 기록이 모자랄 때 무엇을 보게 되는지 보여 주는 예시
    static var sample: NightReport {
        NightReport(snags: [Snag(snag: .phone, count: 5), Snag(snag: .work, count: 2), Snag(snag: .drift, count: 1)],
                    promises: [Promise(text: NightSnag.phone.promises[0], tried: 4, kept: 3),
                               Promise(text: NightSnag.phone.promises[1], tried: 3, kept: 1),
                               Promise(text: NightSnag.work.promises[0], tried: 1, kept: 1)])
    }
}
