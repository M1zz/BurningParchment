// ParchmentFragment.swift
// 취침 30분 전에 불을 끄고 남긴 양피지 한 조각. 조각의 모양은 burnProgress·edgePhase 로 다시 그린다.
// 불을 끈 밤에는 조각을 식혀 두기만 하고, 뒷면의 한 줄은 아침에 적는다 — 자기 전에 폰을 더 붙잡지 않게.

import Foundation

struct ParchmentFragment: Codable, Identifiable, Hashable {
    let id: UUID
    /// 이 조각이 속한 밤의 취침 시각. 하룻밤에 조각은 하나 — 이 값으로 "오늘 밤 이미 껐나"를 가린다.
    let bedtimeDate: Date
    let extinguishedAt: Date
    /// 불을 끈 순간까지 탄 비율 (0~1). 남은 조각 = 1 - burnProgress.
    let burnProgress: Double
    /// 불을 끈 순간 취침까지 남아 있던 시간
    let remainingSeconds: TimeInterval
    /// 타다 만 가장자리의 모양. 불꽃이 흔들리던 그 순간의 위상을 그대로 얼려 둔다.
    let edgePhase: Double
    /// 뒷면에 적은 한 줄. 비어 있으면 아직 적지 않은 것이다.
    var phrase: String
    let createdAt: Date
    /// nil 이면 직접 불어서 끈 조각 (1.1.1 이전 조각에는 이 값이 없다)
    let origin: Origin?

    enum Origin: String, Codable {
        case blownOut
        /// 불을 끄지 못했지만 제시간에 잠든 게 확인된 밤 — 저절로 꺼진 조각
        case fellAsleep
    }

    init(id: UUID = UUID(),
         bedtimeDate: Date,
         extinguishedAt: Date = Date(),
         burnProgress: Double,
         remainingSeconds: TimeInterval,
         edgePhase: Double,
         phrase: String = "",
         createdAt: Date = Date(),
         origin: Origin = .blownOut) {
        self.id = id
        self.bedtimeDate = bedtimeDate
        self.extinguishedAt = extinguishedAt
        self.burnProgress = burnProgress
        self.remainingSeconds = remainingSeconds
        self.edgePhase = edgePhase
        self.phrase = phrase
        self.createdAt = createdAt
        self.origin = origin
    }

    /// 잠든 게 확인돼 저절로 꺼진 조각. 모양은 모서리 한 줌으로 정해 둔다.
    static func fellAsleep(bedtimeDate: Date) -> ParchmentFragment {
        ParchmentFragment(bedtimeDate: bedtimeDate, extinguishedAt: bedtimeDate,
                          burnProgress: 0.965, remainingSeconds: 0,
                          edgePhase: .random(in: 0...100), origin: .fellAsleep)
    }

    var isFellAsleep: Bool { origin == .fellAsleep }
    var isBackWritten: Bool { !phrase.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    /// 29분 30초를 남겼으면 "30분" — 사용자가 본 타이머 숫자와 맞춘다
    var remainingMinutes: Int { Self.minutes(from: remainingSeconds) }

    static func minutes(from seconds: TimeInterval) -> Int {
        max(1, Int((seconds / 60).rounded(.up)))
    }

    /// 새벽 1시 취침이면 달력으로는 다음 날이지만 "그날 밤"은 전날이다.
    /// 취침 시각에서 12시간을 빼면 어느 취침 설정이든 그날 밤의 날짜가 나온다.
    var nightDate: Date { Self.nightDate(ofBedtime: bedtimeDate) }

    static func nightDate(ofBedtime bedtime: Date) -> Date {
        Calendar.current.startOfDay(for: bedtime.addingTimeInterval(-12 * 3600))
    }

    var dateString: String {
        let f = TimeFormat.formatter("yMdE")
        return f.string(from: nightDate)
    }
}
