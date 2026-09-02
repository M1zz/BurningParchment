// ReflectionManager.swift
// 항아리(Urn)와 회고(DayReflection)를 함께 관리.
// 한 항아리에 4종 카테고리의 재 입자가 섞여 쌓임.

import Foundation
import SwiftUI

class ReflectionManager: ObservableObject {
    @Published var urns: [Urn] = []
    @Published var reflections: [DayReflection] = []

    /// 기록 공백을 마지막으로 정리한 날 (그 날까지는 담았거나 날려버렸다).
    @Published private(set) var ashSweptUntil: Date? = nil

    private let keyReflections = "shared_reflections"
    private let keyUrns        = "shared_urns"
    private let keySweptUntil  = "shared_ash_swept_until"
    private let sharedDefaults = UserDefaults(suiteName: "group.com.burningparchment.app")

    init() {
        load()
        migrateLegacyReflectionsIfNeeded()
    }

    // MARK: - Urn CRUD

    @discardableResult
    func createUrn(name: String, emoji: String = "🏺") -> Urn {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalName = trimmed.isEmpty ? String(localized: "이름 없는 항아리") : trimmed
        let urn = Urn(name: finalName, emoji: emoji)
        urns.append(urn)
        urns.sort { $0.createdAt < $1.createdAt }
        saveUrns()
        return urn
    }

    func updateUrn(_ urn: Urn) {
        guard let idx = urns.firstIndex(where: { $0.id == urn.id }) else { return }
        urns[idx] = urn
        saveUrns()
    }

    func deleteUrn(id: UUID) {
        urns.removeAll { $0.id == id }
        // 해당 항아리의 회고도 함께 삭제
        reflections.removeAll { $0.urnId == id }
        saveUrns()
        saveReflections()
    }

    // MARK: - Reflection CRUD

    @discardableResult
    func add(text: String,
             urnId: UUID,
             category: ReflectionCategory,
             keyword: String? = nil,
             tomorrowIntent: String? = nil,
             classificationPoint: CGPoint? = nil,
             date: Date = Date()) -> DayReflection {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let kw = keyword?.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalKeyword = (kw?.isEmpty ?? true) ? nil : kw
        let ti = tomorrowIntent?.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalIntent = (ti?.isEmpty ?? true) ? nil : ti

        let new = DayReflection(
            urnId: urnId,
            date: DayReflection.normalize(date),
            text: trimmed,
            category: category,
            keyword: finalKeyword,
            tomorrowIntent: finalIntent,
            classificationPoint: classificationPoint
        )
        reflections.insert(new, at: 0)
        reflections.sort { $0.createdAt > $1.createdAt }
        saveReflections()
        return new
    }

    func update(_ reflection: DayReflection) {
        guard let idx = reflections.firstIndex(where: { $0.id == reflection.id }) else { return }
        reflections[idx] = reflection
        reflections.sort { $0.createdAt > $1.createdAt }
        saveReflections()
    }

    func delete(id: UUID) {
        reflections.removeAll { $0.id == id }
        saveReflections()
    }

    // MARK: - Queries

    func reflections(in urn: Urn) -> [DayReflection] {
        reflections.filter { $0.urnId == urn.id }
    }

    func reflections(in urn: Urn, category: ReflectionCategory) -> [DayReflection] {
        reflections.filter { $0.urnId == urn.id && $0.category == category }
    }

    /// 항아리가 가득 차 보이는 재의 수. 통산은 30개, 한 달치는 20개 기준.
    static let lifetimeUrnCapacity = 30.0
    static let monthlyUrnCapacity  = 20.0

    /// 채움 비율. scattered(흘려보낸 시간)는 가벼운 먼지라 일반 재의 0.3배 가중치만 부여.
    private func fillLevel(of items: [DayReflection], capacity: Double) -> Double {
        let settled = items.filter { $0.category != .scattered }.count
        let scattered = items.filter { $0.category == .scattered }.count
        let weighted = Double(settled) + Double(scattered) * 0.3
        return min(weighted / capacity, 1.0)
    }

    private func categoryCounts(of items: [DayReflection]) -> [ReflectionCategory: Int] {
        var result: [ReflectionCategory: Int] = [:]
        for r in items {
            result[r.category, default: 0] += 1
        }
        return result
    }

    /// 한 항아리의 통산 채움 비율.
    func fillLevel(for urn: Urn) -> Double {
        fillLevel(of: reflections(in: urn), capacity: Self.lifetimeUrnCapacity)
    }

    /// 한 항아리에서 각 카테고리의 개수.
    func categoryCounts(for urn: Urn) -> [ReflectionCategory: Int] {
        categoryCounts(of: reflections(in: urn))
    }

    // MARK: - Monthly (월별 선반)
    // 선반의 널판 한 칸이 한 달이다. 각 칸에는 그달에 재가 담긴 항아리들이 놓이고,
    // 항아리의 채움과 색 구성도 그달 것만 반영한다.

    /// 선반에 올릴 해들 — 최신 → 과거. 올해는 항상 포함하고, 재가 있는 해까지 거슬러 올라간다.
    var ashYears: [Int] {
        let cal = Calendar.current
        let thisYear = cal.component(.year, from: Date())
        let oldest = reflections.map { cal.component(.year, from: $0.date) }.min() ?? thisYear
        return Array(stride(from: thisYear, through: min(oldest, thisYear), by: -1))
    }

    /// 한 해의 1월~12월 첫날.
    func months(ofYear year: Int) -> [Date] {
        let cal = Calendar.current
        return (1...12).compactMap { cal.date(from: DateComponents(year: year, month: $0, day: 1)) }
    }

    func reflections(inMonth month: Date) -> [DayReflection] {
        guard let interval = Calendar.current.dateInterval(of: .month, for: month) else { return [] }
        return reflections.filter { $0.date >= interval.start && $0.date < interval.end }
    }

    func reflections(in urn: Urn, month: Date) -> [DayReflection] {
        reflections(inMonth: month).filter { $0.urnId == urn.id }
    }

    /// 그달에 재가 담긴 항아리들 (만든 순서 유지).
    func urns(withAshIn month: Date) -> [Urn] {
        let ids = Set(reflections(inMonth: month).compactMap { $0.urnId })
        return urns.filter { ids.contains($0.id) }
    }

    func fillLevel(for urn: Urn, month: Date) -> Double {
        fillLevel(of: reflections(in: urn, month: month), capacity: Self.monthlyUrnCapacity)
    }

    func categoryCounts(for urn: Urn, month: Date) -> [ReflectionCategory: Int] {
        categoryCounts(of: reflections(in: urn, month: month))
    }

    /// 달 항아리 — 그달에 담긴 모든 재(어느 항아리에 넣었든)를 한 항아리로 본다.
    func fillLevel(ofMonth month: Date) -> Double {
        fillLevel(of: reflections(inMonth: month), capacity: Self.monthlyUrnCapacity)
    }

    func categoryCounts(ofMonth month: Date) -> [ReflectionCategory: Int] {
        categoryCounts(of: reflections(inMonth: month))
    }

    var totalReflectionCount: Int { reflections.count }

    var hasReflectionToday: Bool {
        let cal = Calendar.current
        return reflections.contains { cal.isDateInToday($0.date) }
    }

    /// 어제 적은 회고들 중 "내일 어떻게?" 의도가 적힌 항목들.
    /// 오늘 양피지 상단 띠에 노출하기 위한 쿼리.  카테고리와 무관하게 의도만 있으면 노출.
    var yesterdayPendingIntents: [(text: String, intent: String)] {
        let cal = Calendar.current
        let todayStart = cal.startOfDay(for: Date())
        guard let yesterdayStart = cal.date(byAdding: .day, value: -1, to: todayStart) else { return [] }
        return reflections.compactMap { r in
            guard let intent = r.tomorrowIntent, !intent.isEmpty,
                  r.date >= yesterdayStart, r.date < todayStart else { return nil }
            return (r.text, intent)
        }
    }

    // MARK: - Unrecorded Gap (기록 공백 회수)
    // 며칠 앱을 안 열면 그 사이의 재는 아무 데도 담기지 않고 사라진다.
    // 돌아왔을 때 그 구간을 통째로 "날려버릴지 / 의미를 적어 담을지" 한 번 묻고 넘어간다.

    /// 이 일수 이상 비어 있어야 회수를 묻는다. 하루 이틀 건너뛴 것까지 붙잡지는 않는다.
    static let minimumGapDays = 3

    /// 지금 물어볼 만한 공백 구간. 없으면 nil.
    var unrecordedAshGap: (start: Date, end: Date, days: Int)? {
        let cal = Calendar.current
        let todayStart = cal.startOfDay(for: Date())
        guard let end = cal.date(byAdding: .day, value: -1, to: todayStart) else { return nil }

        // 기준점: 마지막 회고 / 마지막 정리 / 첫 항아리 생성일 중 가장 나중.
        var anchors: [Date] = []
        if let last = reflections.map({ cal.startOfDay(for: $0.date) }).max() { anchors.append(last) }
        if let swept = ashSweptUntil { anchors.append(cal.startOfDay(for: swept)) }
        if let firstUrn = urns.map({ cal.startOfDay(for: $0.createdAt) }).min() { anchors.append(firstUrn) }
        // 항아리도 회고도 없으면 아직 시작 전 — 물을 것이 없다.
        guard let anchor = anchors.max() else { return nil }

        guard let start = cal.date(byAdding: .day, value: 1, to: anchor), start <= end else { return nil }
        let days = (cal.dateComponents([.day], from: start, to: end).day ?? 0) + 1
        guard days >= Self.minimumGapDays else { return nil }
        return (start, end, days)
    }

    /// 공백을 정리했다고 표시. 담았든 날려버렸든 다시 묻지 않는다.
    func sweepAsh(through date: Date) {
        let day = Calendar.current.startOfDay(for: date)
        // 되돌아가지 않게 — 항상 앞으로만 움직인다.
        if let current = ashSweptUntil, current >= day { return }
        ashSweptUntil = day
        sharedDefaults?.set(day.timeIntervalSince1970, forKey: keySweptUntil)
    }

    // MARK: - Persistence

    private func saveReflections() {
        guard let data = try? JSONEncoder().encode(reflections) else { return }
        sharedDefaults?.set(data, forKey: keyReflections)
    }

    private func saveUrns() {
        guard let data = try? JSONEncoder().encode(urns) else { return }
        sharedDefaults?.set(data, forKey: keyUrns)
    }

    private func load() {
        if let data = sharedDefaults?.data(forKey: keyReflections),
           let decoded = try? JSONDecoder().decode([DayReflection].self, from: data) {
            reflections = decoded.sorted { $0.createdAt > $1.createdAt }
        }
        if let data = sharedDefaults?.data(forKey: keyUrns),
           let decoded = try? JSONDecoder().decode([Urn].self, from: data) {
            urns = decoded.sorted { $0.createdAt < $1.createdAt }
        }
        if let ts = sharedDefaults?.object(forKey: keySweptUntil) as? Double {
            ashSweptUntil = Date(timeIntervalSince1970: ts)
        }
    }

    // MARK: - Migration
    // 구버전 회고(urnId 없음)들이 있으면 "기본" 항아리를 자동 생성해 일괄 배정.
    // 이 단계는 v1 사용자가 다중 항아리 모델로 자연스럽게 전환되게 해줌.
    // REMOVE AFTER: 충분한 사용자가 새 모델로 넘어간 시점.

    private func migrateLegacyReflectionsIfNeeded() {
        let legacy = reflections.filter { $0.urnId == nil }
        guard !legacy.isEmpty else { return }

        let defaultUrn: Urn
        if let existing = urns.first(where: { $0.name == "기본" }) {
            defaultUrn = existing
        } else {
            defaultUrn = createUrn(name: "기본", emoji: "🏺")
        }

        for i in reflections.indices where reflections[i].urnId == nil {
            reflections[i].urnId = defaultUrn.id
        }
        saveReflections()
    }
}
