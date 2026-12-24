// FragmentManager.swift
// 불을 끄고 모아둔 양피지 조각들

import Foundation
import SwiftUI

class FragmentManager: ObservableObject {
    @Published private(set) var fragments: [ParchmentFragment] = []

    private let key = "parchment_fragments"
    private let sd  = UserDefaults(suiteName: "group.com.burningparchment.app")

    init() { load() }

    // MARK: - Queries

    /// 그 밤에 이미 불을 껐다면 그때 남긴 조각
    func fragment(forBedtime bedDate: Date) -> ParchmentFragment? {
        fragments.first { abs($0.bedtimeDate.timeIntervalSince(bedDate)) < 1 }
    }

    // MARK: - Mutations

    func add(_ fragment: ParchmentFragment) {
        reload()
        // 하룻밤에 조각은 하나 — 같은 밤을 다시 끄면 새 조각으로 바꾼다
        fragments.removeAll { abs($0.bedtimeDate.timeIntervalSince(fragment.bedtimeDate)) < 1 }
        fragments.insert(fragment, at: 0)
        save()
    }

    /// 뒷면에 한 줄을 적는다
    func setPhrase(_ phrase: String, for id: UUID) {
        reload()
        guard let i = fragments.firstIndex(where: { $0.id == id }) else { return }
        fragments[i].phrase = phrase.trimmingCharacters(in: .whitespacesAndNewlines)
        save()
    }

    func delete(_ fragment: ParchmentFragment) {
        reload()
        fragments.removeAll { $0.id == fragment.id }
        save()
    }

    // MARK: - Persistence

    private func save() {
        do {
            sd?.set(try JSONEncoder().encode(fragments), forKey: key)
        } catch {
            AppLog.storage.error("조각 \(self.fragments.count)개를 저장하지 못함: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// 위젯이나 알림에서 끈 조각을 읽어 온다. 고치기 전에도 불러 옛 목록이 새 조각을 덮지 않게 한다.
    func reload() { load() }

    private func load() {
        guard let data = sd?.data(forKey: key) else { return }
        do {
            let decoded = try JSONDecoder().decode([ParchmentFragment].self, from: data)
            let sorted = decoded.sorted { $0.bedtimeDate > $1.bedtimeDate }
            if sorted != fragments { fragments = sorted }
        } catch {
            AppLog.storage.fault("조각을 읽지 못함 (\(data.count) bytes): \(error.localizedDescription, privacy: .public)")
        }
    }
}
