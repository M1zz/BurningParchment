// BedtimeExcuseManager.swift

import Foundation
import SwiftUI

class BedtimeExcuseManager: ObservableObject {
    @Published var excuses: [BedtimeExcuse] = []

    private let key = "bedtime_excuses"
    private let sd  = UserDefaults(suiteName: "group.com.burningparchment.app")

    init() { load() }

    // MARK: - Queries

    func excuse(onNight nightDate: Date) -> BedtimeExcuse? {
        excuses.first { Calendar.current.isDate($0.date, inSameDayAs: nightDate) }
    }

    /// 어젯밤을 돌아보며 고른 약속 — 오늘 밤 하루만 간다
    func promise(forBedtime bedDate: Date) -> String? {
        guard let lastNight = Calendar.current.date(byAdding: .day, value: -1,
                                                    to: ParchmentFragment.nightDate(ofBedtime: bedDate)),
              let promise = excuse(onNight: lastNight)?.nextAction, !promise.isEmpty else { return nil }
        return promise
    }

    // MARK: - Mutations

    /// 하룻밤에 하나만 남긴다 — 다시 답하면 고쳐 쓴다. nightDate 는 그 밤의 날짜다.
    func note(_ snag: NightSnag, promise: String = "", onNight nightDate: Date) {
        excuses.removeAll { Calendar.current.isDate($0.date, inSameDayAs: nightDate) }
        excuses.insert(BedtimeExcuse(date: nightDate, reason: snag.label,
                                     nextAction: promise.trimmingCharacters(in: .whitespacesAndNewlines),
                                     snag: snag), at: 0)
        save()
    }

    // MARK: - Persistence

    private func save() {
        guard let data = try? JSONEncoder().encode(excuses) else { return }
        sd?.set(data, forKey: key)
    }

    private func load() {
        guard let data = sd?.data(forKey: key) else { return }
        guard let decoded = try? JSONDecoder().decode([BedtimeExcuse].self, from: data) else {
            // 못 읽은 원본을 옆에 남긴다 — 빈 목록으로 시작해 다음 저장이 덮어써도 되찾을 수 있게
            sd?.set(data, forKey: key + ".unreadable")
            return
        }
        excuses = decoded.sorted { $0.createdAt > $1.createdAt }
    }
}
