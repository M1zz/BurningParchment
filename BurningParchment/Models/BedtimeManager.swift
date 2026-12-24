// BedtimeManager.swift
// 기상시간~취침시간 기준으로 하루 남은 시간을 관리

import SwiftUI
import Combine
import UserNotifications
import WidgetKit
import ActivityKit

enum PeriodType: String, CaseIterable, Identifiable {
    case day = "1일"
    case week = "1주"
    case month = "1달"
    case year = "1년"
    /// 불타는 자유시간 (프로) — 일주일 중 나만의 시간이 지날 때만 탄다. 값은 FreeTimeManager 가 낸다.
    case freeTime = "자유"
    case deadline = "D-Day"
    var id: String { rawValue }

    /// 넘기는 순서 — 일 · 주 · 달 · 해로 시간이 이어지고, 남은 시간은 그 뒤에 따로 선다. 설정에서 끌 수 있다.
    static let pageOrder: [PeriodType] = [.day, .week, .month, .year, .freeTime]

    /// UI 표시용 이름.  rawValue는 UserDefaults(hiddenPeriods)에 저장되는 키라 로컬라이즈하지 않음.
    var displayName: String {
        switch self {
        case .day:      return String(localized: "1일")
        case .week:     return String(localized: "1주")
        case .month:    return String(localized: "1달")
        case .year:     return String(localized: "1년")
        case .freeTime: return String(localized: "남은 시간")
        case .deadline: return "D-Day"
        }
    }
}

enum IndicatorShape: String, CaseIterable, Identifiable {
    case dot  = "dot"
    case pill = "pill"
    case line = "line"
    case bar  = "bar"
    var id: String { rawValue }
    var label: String {
        switch self {
        case .dot:  return String(localized: "점")
        case .pill: return String(localized: "캡슐")
        case .line: return String(localized: "선")
        case .bar:  return String(localized: "바")
        }
    }
}

/// 잠금화면·다이나믹 아일랜드의 실시간 현황을 언제 띄울지.
/// 다이나믹 아일랜드는 누르면 늘 앱이 열리고 iOS 가 이걸 막을 방법을 주지 않는다 —
/// 하루 종일 떠 있으면 화면 위쪽을 건드릴 때마다 앱으로 넘어가서, 기본은 잠들기 전 1시간만 띄운다.
enum LiveActivityMode: String, CaseIterable, Identifiable {
    case off
    case beforeBed
    case allDay
    var id: String { rawValue }
    var label: String {
        switch self {
        case .off:       return String(localized: "끄기")
        case .beforeBed: return String(localized: "잠들기 전")
        case .allDay:    return String(localized: "하루 종일")
        }
    }
    func shows(remaining: TimeInterval) -> Bool {
        switch self {
        case .off:       return false
        case .beforeBed: return remaining <= 3600
        case .allDay:    return true
        }
    }
}

/// 화면이 바로 읽는 값이고 Siri 인텐트도 메인에서 고친다 — 메인 밖에서는 건드리지 않는다.
@MainActor
class BedtimeManager: ObservableObject {
    // MARK: - Published Properties
    @Published var bedtimeHour: Int {
        didSet { if !isBatchUpdating { save() } }
    }
    @Published var bedtimeMinute: Int {
        didSet { if !isBatchUpdating { save() } }
    }
    @Published var wakeHour: Int {
        didSet { if !isBatchUpdating { save() } }
    }
    @Published var wakeMinute: Int {
        didSet { if !isBatchUpdating { save() } }
    }

    private var isBatchUpdating = false
    @Published var remainingSeconds: TimeInterval = 0
    @Published var totalSeconds: TimeInterval = 0
    @Published var progress: Double = 0.0
    @Published var isCountdownActive: Bool = false
    @Published var isBeforeWakeTime: Bool = true
    @Published var selectedPeriod: PeriodType = .day
    // 수면 구간 진행률: 0 = 취침 직후, 1 = 기상 직전
    @Published var sleepProgress: Double = 0
    @Published var hiddenPeriods: Set<String> = [] {
        didSet { saveHiddenPeriods() }
    }
    @Published var indicatorVisible: Bool = true {
        didSet { saveIndicatorSettings() }
    }
    @Published var indicatorShape: IndicatorShape = .dot {
        didSet { saveIndicatorSettings() }
    }
    @Published var indicatorSymbol: String = "" {
        didSet { saveIndicatorSettings() }
    }
    @Published var liveActivityMode: LiveActivityMode = .beforeBed {
        didSet {
            sharedDefaults?.set(liveActivityMode.rawValue, forKey: "liveActivityMode")
            recalculate()
        }
    }

    private var timer: Timer?
    private var scheduledNotifBedDate: Date?
    private(set) var currentBedDate: Date = .distantFuture
    /// 지금 지나고 있는 밤(취침~기상). 낮이면 nil — 이 동안 "내일의 양피지"가 탄다.
    @Published private(set) var currentNight: DateInterval?
    /// 가장 최근에 끝난 밤. 낮 동안 아침 확인에 쓴다.
    private(set) var lastNight: DateInterval?
    private var liveActivity: Activity<BedtimeActivityAttributes>?
    private var lastLiveActivityUpdate: Date = .distantPast
    /// 실시간 현황을 띄워 본 취침 시각. 꺼 두었거나 거절되면 매초 다시 묻지 않고 그 밤은 그대로 둔다.
    private var liveActivityTriedFor: Date?

    private let sharedDefaults = UserDefaults(suiteName: "group.com.burningparchment.app")

    // MARK: - UserDefaults Keys
    private let keyBedH = "bedtimeHour"
    private let keyBedM = "bedtimeMinute"
    private let keyWakeH = "wakeHour"
    private let keyWakeM = "wakeMinute"
    private let keyHiddenPeriods = "hiddenPeriods"

    // MARK: - Computed Properties
    var bedtimeString: String { formatTime(hour: bedtimeHour, minute: bedtimeMinute) }
    var wakeTimeString: String { formatTime(hour: wakeHour, minute: wakeMinute) }

    var periodProgress: Double { progress(for: selectedPeriod) }

    var periodRemainingString: String { remainingString(for: selectedPeriod) }

    /// 그 기간의 양피지가 얼마나 탔는지 — 큰 화면과 한눈에 보기가 같은 값을 쓴다
    func progress(for period: PeriodType) -> Double {
        switch period {
        case .day: return progress
        case .week: return weekProgress
        case .month: return monthProgress
        case .year: return yearProgress
        case .freeTime, .deadline: return 0
        }
    }

    func remainingString(for period: PeriodType) -> String {
        switch period {
        case .day: return remainingTimeString
        case .week: return formatRemainingDays(weekRemainingDays)
        case .month: return formatRemainingDays(monthRemainingDays)
        case .year: return formatRemainingDays(yearRemainingDays)
        case .freeTime, .deadline: return ""
        }
    }

    var periodLabel: String {
        switch selectedPeriod {
        case .day: return String(localized: "취침까지 남은 시간")
        case .week: return String(localized: "이번 주 남은 시간")
        case .month: return String(localized: "이번 달 남은 시간")
        case .year: return String(localized: "올해 남은 시간")
        case .freeTime: return String(localized: "이번 주 남은 자유시간")
        case .deadline: return String(localized: "데드라인까지")
        }
    }

    var periodStartLabel: String {
        let cal = Calendar.current
        let now = Date()
        switch selectedPeriod {
        case .day:      return wakeTimeString
        case .week, .freeTime: return shortDateString(thisMondayMidnight(from: now, cal: cal))
        case .month:    return shortDateString(firstOfThisMonth(from: now, cal: cal))
        case .year:     return "1/1"
        case .deadline: return shortDateString(now)
        }
    }

    var periodEndLabel: String {
        let cal = Calendar.current
        let now = Date()
        switch selectedPeriod {
        case .day: return bedtimeString
        case .week, .freeTime:
            let sun = cal.date(byAdding: .day, value: -1, to: nextMondayMidnight(from: now, cal: cal))!
            return shortDateString(sun)
        case .month:
            let lastDay = cal.date(byAdding: .day, value: -1, to: firstOfNextMonth(from: now, cal: cal))!
            return shortDateString(lastDay)
        case .year:     return "12/31"
        case .deadline: return ""
        }
    }

    var periodStartIcon: String {
        switch selectedPeriod {
        case .day:      return "sunrise.fill"
        case .deadline: return "flag"
        default:        return "calendar"
        }
    }

    var periodEndIcon: String {
        switch selectedPeriod {
        case .day:      return "moon.fill"
        case .deadline: return "flag.fill"
        default:        return "flag.checkered"
        }
    }

    /// 기간 시작·끝의 짧은 날짜. 언어마다 순서·구분자가 다르다(미국 10/1 · 영국 1/10 · 독일 1.10.).
    /// 한국어는 예전처럼 "10/1" 로 둔다(포맷터는 "10. 1." 로 써서 좁은 자리에서 길어진다).
    private func shortDateString(_ date: Date) -> String {
        let cal = Calendar.current
        if Locale.current.language.languageCode?.identifier == "ko" {
            return "\(cal.component(.month, from: date))/\(cal.component(.day, from: date))"
        }
        return date.formatted(.dateTime.month(.defaultDigits).day())
    }

    // MARK: - Calendar Boundary Helpers

    private func midnight(of date: Date, cal: Calendar) -> Date {
        var c = cal.dateComponents([.year, .month, .day], from: date)
        c.hour = 0; c.minute = 0; c.second = 0
        return cal.date(from: c)!
    }

    private func nextMondayMidnight(from now: Date, cal: Calendar) -> Date {
        let weekday = cal.component(.weekday, from: now) // 1=Sun…7=Sat
        let days = weekday == 2 ? 7 : (9 - weekday) % 7
        return cal.date(byAdding: .day, value: days, to: midnight(of: now, cal: cal))!
    }

    private func thisMondayMidnight(from now: Date, cal: Calendar) -> Date {
        let weekday = cal.component(.weekday, from: now)
        let days = weekday == 1 ? 6 : weekday - 2
        return cal.date(byAdding: .day, value: -days, to: midnight(of: now, cal: cal))!
    }

    private func firstOfNextMonth(from now: Date, cal: Calendar) -> Date {
        var c = cal.dateComponents([.year, .month], from: now)
        c.month! += 1; c.day = 1; c.hour = 0; c.minute = 0; c.second = 0
        return cal.date(from: c)!
    }

    private func firstOfThisMonth(from now: Date, cal: Calendar) -> Date {
        var c = cal.dateComponents([.year, .month], from: now)
        c.day = 1; c.hour = 0; c.minute = 0; c.second = 0
        return cal.date(from: c)!
    }

    private func jan1NextYear(from now: Date, cal: Calendar) -> Date {
        var c = DateComponents()
        c.year = cal.component(.year, from: now) + 1
        c.month = 1; c.day = 1; c.hour = 0; c.minute = 0; c.second = 0
        return cal.date(from: c)!
    }

    private func jan1ThisYear(from now: Date, cal: Calendar) -> Date {
        var c = DateComponents()
        c.year = cal.component(.year, from: now)
        c.month = 1; c.day = 1; c.hour = 0; c.minute = 0; c.second = 0
        return cal.date(from: c)!
    }

    private var weekProgress: Double {
        let cal = Calendar.current; let now = Date()
        let start = thisMondayMidnight(from: now, cal: cal)
        let end   = nextMondayMidnight(from: now, cal: cal)
        let total = max(end.timeIntervalSince(start), 1)
        return min(max(1.0 - end.timeIntervalSince(now) / total, 0), 1)
    }

    private var weekRemainingDays: Double {
        let cal = Calendar.current
        return max(nextMondayMidnight(from: Date(), cal: cal).timeIntervalSince(Date()), 0) / 86400.0
    }

    private var monthProgress: Double {
        let cal = Calendar.current; let now = Date()
        let start = firstOfThisMonth(from: now, cal: cal)
        let end   = firstOfNextMonth(from: now, cal: cal)
        let total = max(end.timeIntervalSince(start), 1)
        return min(max(1.0 - end.timeIntervalSince(now) / total, 0), 1)
    }

    private var monthRemainingDays: Double {
        let cal = Calendar.current
        return max(firstOfNextMonth(from: Date(), cal: cal).timeIntervalSince(Date()), 0) / 86400.0
    }

    private var yearProgress: Double {
        let cal = Calendar.current; let now = Date()
        let start = jan1ThisYear(from: now, cal: cal)
        let end   = jan1NextYear(from: now, cal: cal)
        let total = max(end.timeIntervalSince(start), 1)
        return min(max(1.0 - end.timeIntervalSince(now) / total, 0), 1)
    }

    private var yearRemainingDays: Double {
        let cal = Calendar.current
        return max(jan1NextYear(from: Date(), cal: cal).timeIntervalSince(Date()), 0) / 86400.0
    }

    private func formatRemainingDays(_ remaining: Double) -> String {
        let total = Int(max(remaining, 0) * 86400)
        let days  = total / 86400
        let hours = (total % 86400) / 3600
        let mins  = (total % 3600) / 60
        let secs  = total % 60
        var parts: [String] = []
        if days > 0 { parts.append(String(localized: "\(days)일")) }
        parts += [String(localized: "\(hours)시간"), String(localized: "\(mins)분"), String(localized: "\(secs)초")]
        return parts.joined(separator: " ")
    }

    var remainingKoreanString: String {
        let total = Int(max(remainingSeconds, 0))
        let d = total / 86400
        let h = (total % 86400) / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        var parts: [String] = []
        if d > 0 { parts.append(String(localized: "\(d)일")) }
        parts += [String(localized: "\(h)시간"), String(localized: "\(m)분"), String(localized: "\(s)초")]
        return parts.joined(separator: " ")
    }

    var remainingTimeString: String {
        let h = Int(remainingSeconds) / 3600
        let m = (Int(remainingSeconds) % 3600) / 60
        let s = Int(remainingSeconds) % 60
        return [h, m, s].map(TimeFormat.twoDigits).joined(separator: ":")
    }

    /// 후 불어 불을 끌 수 있는 시간 — 취침 30분 전부터. 취침 이후에는 내일의 양피지를 끈다.
    static let blowOutWindowSeconds = TonightFire.window

    var isInBlowOutWindow: Bool {
        isCountdownActive && remainingSeconds > 0 && remainingSeconds <= Self.blowOutWindowSeconds
    }

    var remainingHours: Int { Int(remainingSeconds) / 3600 }
    var remainingMinutes: Int { (Int(remainingSeconds) % 3600) / 60 }
    var remainingSecs: Int { Int(remainingSeconds) % 60 }

    // MARK: - Init
    init() {
        let sd = UserDefaults(suiteName: "group.com.burningparchment.app")
        let ud = UserDefaults.standard

        // 마이그레이션 먼저 실행 — 구버전 사용자 데이터가 App Group으로 복원됨
        Self.runMigrations(appGroup: sd, standard: ud)

        // App Group에서 읽기 (마이그레이션 완료 후 반드시 값이 있음)
        self.wakeHour      = sd?.object(forKey: "wakeHour")      as? Int ?? ud.object(forKey: "wakeHour")      as? Int ?? 7
        self.wakeMinute    = sd?.object(forKey: "wakeMinute")    as? Int ?? ud.object(forKey: "wakeMinute")    as? Int ?? 0
        self.bedtimeHour   = sd?.object(forKey: "bedtimeHour")   as? Int ?? ud.object(forKey: "bedtimeHour")   as? Int ?? 23
        self.bedtimeMinute = sd?.object(forKey: "bedtimeMinute") as? Int ?? ud.object(forKey: "bedtimeMinute") as? Int ?? 0

        if let arr = sd?.object(forKey: "hiddenPeriods") as? [String]
            ?? ud.object(forKey: "hiddenPeriods") as? [String] {
            self.hiddenPeriods = Set(arr)
        }
        self.indicatorVisible = sd?.object(forKey: "indicatorVisible") as? Bool
            ?? ud.object(forKey: "indicatorVisible") as? Bool ?? true
        if let shapeRaw = sd?.string(forKey: "indicatorShape")
            ?? ud.string(forKey: "indicatorShape") {
            self.indicatorShape = IndicatorShape(rawValue: shapeRaw) ?? .dot
        }
        self.indicatorSymbol = sd?.string(forKey: "indicatorSymbol")
            ?? ud.string(forKey: "indicatorSymbol") ?? ""
        self.liveActivityMode = sd?.string(forKey: "liveActivityMode").flatMap(LiveActivityMode.init) ?? .beforeBed

        // 기본값 포함 현재 설정을 App Group에 즉시 확정 기록
        sd?.set(self.bedtimeHour,   forKey: "bedtimeHour")
        sd?.set(self.bedtimeMinute, forKey: "bedtimeMinute")
        sd?.set(self.wakeHour,      forKey: "wakeHour")
        sd?.set(self.wakeMinute,    forKey: "wakeMinute")
        sd?.synchronize()

        // 처음 온 사람에게는 안내가 끝난 뒤에 묻는다 — 첫 화면을 권한 창이 덮지 않게
        if ud.bool(forKey: LaunchAudience.onboardingKey) { requestNotificationPermission() }
        reconnectLiveActivity()
        startMonitoring()
    }

    // MARK: - 마이그레이션 (구버전 UserDefaults.standard → App Group)
    //
    // 버전별 마이그레이션 계획:
    //   v1 [현재, 앱 v1.1.x]: standard → App Group 복사   REMOVE AFTER: 앱 v2.0.0
    //   v2 [예약, 앱 v2.0.x]: standard 잔여 데이터 정리   REMOVE AFTER: 앱 v3.0.0
    //
    // 각 단계는 완료 플래그("migration_vN_done")를 App Group에 기록해 한 번만 실행됨.
    // 충분한 사용자가 업데이트한 시점에 해당 블록을 삭제하면 마이그레이션 코드가 사라짐.

    private static func runMigrations(appGroup sd: UserDefaults?, standard ud: UserDefaults) {

        // ── v0: 앱 로컬 컨테이너 → App Group 복구 마이그레이션 ─────────────────
        // xcodegen이 CODE_SIGN_ENTITLEMENTS를 누락시킨 빌드에서는 App Group 엔타이틀먼트 없이
        // 실행되어, UserDefaults(suiteName:)가 앱 자체 컨테이너에 데이터를 저장했음.
        // App Group 복구 후 첫 실행 시 해당 plist 파일에서 데이터를 App Group으로 이전.
        // REMOVE AFTER: 앱 v2.0.0 출시 후
        if sd?.bool(forKey: "migration_v0_done") != true {
            recoverFromLocalSuite(to: sd)
            sd?.set(true, forKey: "migration_v0_done")
            sd?.synchronize()
        }

        // ── v1: UserDefaults.standard → App Group ──────────────────────────────
        // 앱 v1.0.x 사용자는 설정이 standard에 저장되어 위젯이 기본값을 표시하는 버그가 있었음.
        // 이 단계에서 App Group으로 복사해 위젯 데이터 연동을 정상화함.
        // REMOVE AFTER: 앱 v2.0.0 출시 후 (대부분 사용자 업데이트 완료 시점)
        if sd?.bool(forKey: "migration_v1_done") != true {
            let settingsKeys = ["bedtimeHour", "bedtimeMinute", "wakeHour", "wakeMinute", "hiddenPeriods"]
            for key in settingsKeys {
                // App Group에 이미 값이 있으면 덮어쓰지 않음 (새 설정 보존)
                if sd?.object(forKey: key) == nil, let value = ud.object(forKey: key) {
                    sd?.set(value, forKey: key)
                }
            }
            // 데드라인 데이터 마이그레이션
            if sd?.data(forKey: "shared_deadlines") == nil,
               let data = ud.data(forKey: "deadlines_v1") {
                sd?.set(data, forKey: "shared_deadlines")
            }
            sd?.set(true, forKey: "migration_v1_done")
        }

        // ── v2: standard 잔여 데이터 정리 (예약) ───────────────────────────────
        // 충분한 사용자가 v1 마이그레이션을 완료한 뒤 아래 주석을 해제해 활성화.
        // REMOVE AFTER: 앱 v3.0.0 출시 후
        //
        // if sd?.bool(forKey: "migration_v2_done") != true {
        //     for key in ["bedtimeHour", "bedtimeMinute", "wakeHour", "wakeMinute",
        //                 "hiddenPeriods", "deadlines_v1"] {
        //         ud.removeObject(forKey: key)
        //     }
        //     sd?.set(true, forKey: "migration_v2_done")
        // }
    }

    // MARK: - v0 복구: 로컬 plist → App Group

    // App Group 엔타이틀먼트 없이 빌드된 버전이 앱 자체 컨테이너에 저장한 데이터를 복구.
    // UserDefaults(suiteName:)는 엔타이틀먼트가 없을 때 앱 샌드박스의
    // Library/Preferences/{suiteName}.plist 에 저장하므로, 그 파일을 직접 읽어 이전.
    private static func recoverFromLocalSuite(to sd: UserDefaults?) {
        guard let sd else { return }

        guard let libraryURL = FileManager.default.urls(
            for: .libraryDirectory, in: .userDomainMask
        ).first else { return }

        let plistURL = libraryURL
            .appendingPathComponent("Preferences")
            .appendingPathComponent("group.com.burningparchment.app.plist")

        guard FileManager.default.fileExists(atPath: plistURL.path),
              let rawData = try? Data(contentsOf: plistURL),
              let dict = try? PropertyListSerialization.propertyList(
                  from: rawData, options: [], format: nil
              ) as? [String: Any]
        else { return }

        // App Group에 없는 키만 복사 (새 데이터를 덮어쓰지 않음)
        for (key, value) in dict {
            if sd.object(forKey: key) == nil {
                sd.set(value, forKey: key)
            }
        }
        sd.synchronize()
    }

    // MARK: - Batch Settings Update
    // 4개 프로퍼티를 한 번에 갱신해 중간 상태 save() 호출을 방지
    func updateSettings(wakeHour: Int, wakeMinute: Int, bedHour: Int, bedMinute: Int) {
        isBatchUpdating = true
        self.wakeHour = wakeHour
        self.wakeMinute = wakeMinute
        self.bedtimeHour = bedHour
        self.bedtimeMinute = bedMinute
        isBatchUpdating = false
        save()
    }

    // MARK: - Save
    private func save() {
        // App Group에 저장 — 위젯이 동일한 컨테이너에서 바로 읽음
        sharedDefaults?.set(bedtimeHour,   forKey: keyBedH)
        sharedDefaults?.set(bedtimeMinute, forKey: keyBedM)
        sharedDefaults?.set(wakeHour,      forKey: keyWakeH)
        sharedDefaults?.set(wakeMinute,    forKey: keyWakeM)
        // 위젯 프로세스가 읽기 전에 공유 파일에 즉시 반영
        sharedDefaults?.synchronize()

        scheduledNotifBedDate = nil
        recalculate()
        WidgetCenter.shared.reloadAllTimelines()
    }

    // MARK: - Timer
    func startMonitoring() {
        timer?.invalidate()
        recalculate()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            // 메인 런루프에 건 타이머라 늘 메인에서 불린다
            MainActor.assumeIsolated { self?.recalculate() }
        }
        // 1초 단위 표시라 조금 밀려도 보이지 않는다 — 시스템이 깨어나는 때에 묶을 수 있게 둔다
        timer?.tolerance = 0.1
    }

    /// 스크린샷(-demoProgress)에서만 옮긴다. 늘 0 이다.
    static var clockOffset: TimeInterval = 0

    func recalculate() {
        let now = Date().addingTimeInterval(Self.clockOffset)
        let cal = Calendar.current

        var wakeComps = cal.dateComponents([.year, .month, .day], from: now)
        wakeComps.hour = wakeHour
        wakeComps.minute = wakeMinute
        wakeComps.second = 0
        guard let todayWake = cal.date(from: wakeComps) else { return }

        let wakeDate: Date
        let bedDate: Date

        if now >= todayWake {
            wakeDate = todayWake
            var bedComps = cal.dateComponents([.year, .month, .day], from: todayWake)
            bedComps.hour = bedtimeHour
            bedComps.minute = bedtimeMinute
            bedComps.second = 0
            guard var bd = cal.date(from: bedComps) else { return }
            if bd <= wakeDate { bd = cal.date(byAdding: .day, value: 1, to: bd)! }
            bedDate = bd
        } else {
            let yesterdayWake = cal.date(byAdding: .day, value: -1, to: todayWake)!
            var bedComps = cal.dateComponents([.year, .month, .day], from: yesterdayWake)
            bedComps.hour = bedtimeHour
            bedComps.minute = bedtimeMinute
            bedComps.second = 0
            guard var bd = cal.date(from: bedComps) else { return }
            if bd <= yesterdayWake { bd = cal.date(byAdding: .day, value: 1, to: bd)! }

            if now < bd {
                wakeDate = yesterdayWake
                bedDate = bd
            } else {
                // 수면 구간: 어제 취침 ~ 오늘 기상
                setNight(DateInterval(start: bd, end: todayWake))
                set(\.isBeforeWakeTime, true)
                set(\.isCountdownActive, false)
                set(\.progress, 0)
                set(\.remainingSeconds, todayWake.timeIntervalSince(now))
                set(\.totalSeconds, 0)
                let totalSleep = todayWake.timeIntervalSince(bd)
                set(\.sleepProgress, totalSleep > 0 ? min(max(now.timeIntervalSince(bd) / totalSleep, 0), 1) : 0)
                return
            }
        }

        currentBedDate = bedDate
        let total = bedDate.timeIntervalSince(wakeDate)
        let remaining = bedDate.timeIntervalSince(now)

        if remaining <= 0 {
            // 수면 구간: 오늘 취침 ~ 내일 기상
            set(\.isCountdownActive, false)
            set(\.isBeforeWakeTime, false)
            set(\.progress, 1.0)
            set(\.remainingSeconds, 0)
            set(\.totalSeconds, total)
            let nextWake = cal.date(byAdding: .day, value: 1, to: wakeDate)!
            setNight(DateInterval(start: bedDate, end: max(nextWake, bedDate.addingTimeInterval(1))))
            let totalSleep = nextWake.timeIntervalSince(bedDate)
            set(\.sleepProgress, totalSleep > 0 ? min(max(now.timeIntervalSince(bedDate) / totalSleep, 0), 1) : 0)
            endLiveActivity()
        } else {
            setNight(nil)
            lastNight = previousNight(endingAt: wakeDate, cal: cal)
            set(\.isCountdownActive, true)
            set(\.isBeforeWakeTime, false)
            set(\.sleepProgress, 0)
            set(\.remainingSeconds, remaining)
            set(\.totalSeconds, max(total, 1))
            set(\.progress, min(max(1.0 - (remaining / total), 0.0), 1.0))

            if scheduledNotifBedDate != bedDate {
                scheduleNotification(bedDate: bedDate)
                scheduledNotifBedDate = bedDate
            }
            if TonightFire.isOut(bed: bedDate) {
                liveActivity = nil   // 불을 끈 밤에는 다시 띄우지 않는다
            } else if !liveActivityMode.shows(remaining: remaining) {
                endLiveActivity(immediately: true)
            } else if liveActivity == nil {
                startLiveActivity(bedDate: bedDate)
            } else {
                updateLiveActivity(bedDate: bedDate)
            }
        }

    }

    /// 같은 값이면 쓰지 않는다. @Published 는 같은 값을 써도 알려서, 매초 앱 전체가 다시 그려졌다.
    private func set<T: Equatable>(_ keyPath: ReferenceWritableKeyPath<BedtimeManager, T>, _ value: T) {
        if self[keyPath: keyPath] != value { self[keyPath: keyPath] = value }
    }

    private func setNight(_ night: DateInterval?) {
        if currentNight != night { currentNight = night }
    }

    /// wakeDate 에 끝나는 밤 — 전날 기상 시각 기준으로 취침 시각을 잡는다
    private func previousNight(endingAt wakeDate: Date, cal: Calendar) -> DateInterval? {
        guard let prevWake = cal.date(byAdding: .day, value: -1, to: wakeDate) else { return nil }
        var comps = cal.dateComponents([.year, .month, .day], from: prevWake)
        comps.hour = bedtimeHour
        comps.minute = bedtimeMinute
        comps.second = 0
        guard var bd = cal.date(from: comps) else { return nil }
        if bd <= prevWake { bd = cal.date(byAdding: .day, value: 1, to: bd)! }
        guard bd < wakeDate else { return nil }
        return DateInterval(start: bd, end: wakeDate)
    }

    // MARK: - Hidden Periods Persistence
    private func saveHiddenPeriods() {
        sharedDefaults?.set(Array(hiddenPeriods), forKey: keyHiddenPeriods)
        if hiddenPeriods.contains(selectedPeriod.rawValue) {
            let visible = PeriodType.pageOrder.first { !hiddenPeriods.contains($0.rawValue) }
            selectedPeriod = visible ?? .day
        }
    }

    private func saveIndicatorSettings() {
        sharedDefaults?.set(indicatorVisible, forKey: "indicatorVisible")
        sharedDefaults?.set(indicatorShape.rawValue, forKey: "indicatorShape")
        sharedDefaults?.set(indicatorSymbol, forKey: "indicatorSymbol")
    }

    // MARK: - Helpers
    private func formatTime(hour: Int, minute: Int) -> String {
        TimeFormat.short(hour: hour, minute: minute)
    }

    // MARK: - Notifications
    func requestNotificationPermission() {
        #if DEBUG
        if DebugLaunch.skipNotifications { return }
        #endif
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    private func scheduleNotification(bedDate: Date) {
        #if DEBUG
        // 새로 만든 시뮬레이터는 알림 서비스가 답하지 않아 여기서 멈춘다 — 화면 확인용 실행에서는 건너뛴다
        if DebugLaunch.skipNotifications { return }
        #endif
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: NightNotice.allIDs)
        // 앱을 열었으면 지난밤의 알림은 더 볼 것이 없다
        center.removeDeliveredNotifications(withIdentifiers: NightNotice.allIDs)
        // 원격으로 꺼 두면 예약했던 것도 지운 채로 둔다
        guard BurningFlag.bedtimeReminder.isEnabled else { return }

        let notices = NightNotice.plan(
            bedDate: bedDate, now: Date(),
            promise: BedtimeExcuseManager().promise(forBedtime: bedDate),
            lateSeconds: lastNight.flatMap { NightManager().record(forBedtime: $0.start)?.charredSeconds } ?? 0,
            isOut: TonightFire.isOut(bed: bedDate))
        for notice in notices {
            let content = UNMutableNotificationContent()
            content.title = notice.title
            content.body = notice.body
            content.sound = notice.isQuiet ? nil : .default
            if notice.canPutOut { content.categoryIdentifier = FireNotice.category }
            let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: notice.date)
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            center.add(UNNotificationRequest(identifier: notice.id, content: content, trigger: trigger))
        }
    }

    /// 어젯밤을 답해 오늘의 약속이 바뀌었다
    func refreshNotices() {
        guard isCountdownActive else { return }
        scheduleNotification(bedDate: currentBedDate)
    }

    /// 불을 껐다 — 오늘 밤에는 더 부르지 않는다
    func fireWentOut(bedDate: Date) {
        liveActivity = nil
        Task { await TonightFire.markOut(bed: bedDate) }
    }

    // MARK: - Live Activity

    private func startLiveActivity(bedDate: Date) {
        #if DEBUG
        if DebugLaunch.skipNotifications { return }   // 스크린샷용 실행에서는 권한 창·실시간 현황을 띄우지 않는다
        #endif
        // 원격으로 꺼 두었거나, 지난 실행들이 연달아 끝나지 못해 세이프 모드로 열렸으면 띄우지 않는다
        guard BurningFlag.liveActivity.isEnabled, !AppLaunch.isSafeMode else { return }
        guard liveActivity == nil, liveActivityTriedFor != bedDate else { return }
        liveActivityTriedFor = bedDate
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }

        // 켜자마자는 떠 있던 것이 아직 안 보일 수 있다. 같은 밤의 것이 있으면 이어 쓰고, 나머지는 내린다 — 늘 하나만 뜬다
        let shown = Activity<BedtimeActivityAttributes>.activities.filter { $0.activityState == .active || $0.activityState == .stale }
        let mine = shown.first { $0.content.state.bedtimeDate == bedDate }
        let others = shown.filter { $0.id != mine?.id }
        if !others.isEmpty { Task { for activity in others { await activity.end(nil, dismissalPolicy: .immediate) } } }
        if let mine {
            liveActivity = mine
            return
        }

        let attrs = BedtimeActivityAttributes(bedtimeString: bedtimeString)
        let state = BedtimeActivityAttributes.ContentState(
            remainingSeconds: remainingSeconds,
            progress: progress,
            bedtimeDate: bedDate,
            showMiniParchment: true
        )
        do {
            liveActivity = try Activity<BedtimeActivityAttributes>.request(
                attributes: attrs,
                content: ActivityContent(state: state, staleDate: Self.staleDate(bedDate)),
                pushType: nil
            )
            AppLog.liveActivity.info("실시간 현황 시작")
        } catch {
            // 사용자가 실시간 현황을 꺼 두었거나 시스템 한도에 걸린 경우 — 앱은 그대로 쓸 수 있다
            AppLog.liveActivity.error("실시간 현황을 시작하지 못함: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func updateLiveActivity(bedDate: Date) {
        guard let activity = liveActivity else { return }
        guard Date().timeIntervalSince(lastLiveActivityUpdate) >= 30 else { return }
        lastLiveActivityUpdate = Date()

        let state = BedtimeActivityAttributes.ContentState(
            remainingSeconds: remainingSeconds,
            progress: progress,
            bedtimeDate: bedDate,
            showMiniParchment: true
        )
        Task { await activity.update(ActivityContent(state: state, staleDate: Self.staleDate(bedDate))) }
    }

    /// 앱이 깨어 있지 않아도 이때 화면이 한 번 바뀐다 — 불을 끌 수 있게 되는 때, 이미 그 안이면 취침 시각
    private static func staleDate(_ bedDate: Date) -> Date {
        let opens = bedDate.addingTimeInterval(-TonightFire.window)
        return opens > Date() ? opens : bedDate
    }

    /// immediately — 설정이나 시간대 때문에 숨길 때. 이 앱이 띄운 실시간 현황을 모두 바로 내린다.
    private func endLiveActivity(immediately: Bool = false) {
        if immediately {
            liveActivity = nil
            liveActivityTriedFor = nil   // 다시 보일 때가 되면 한 번 더 띄운다
            let all = Activity<BedtimeActivityAttributes>.activities
            guard !all.isEmpty else { return }
            Task { for activity in all { await activity.end(nil, dismissalPolicy: .immediate) } }
            return
        }
        guard let activity = liveActivity else { return }
        let final = BedtimeActivityAttributes.ContentState(
            remainingSeconds: 0, progress: 1.0,
            bedtimeDate: Date(), showMiniParchment: false
        )
        Task {
            await activity.end(ActivityContent(state: final, staleDate: nil),
                               dismissalPolicy: .after(Date().addingTimeInterval(30)))
        }
        liveActivity = nil
    }

    private func reconnectLiveActivity() {
        guard !AppLaunch.isSafeMode else { return }
        liveActivity = Activity<BedtimeActivityAttributes>.activities.first { $0.activityState == .active || $0.activityState == .stale }
    }

    deinit { timer?.invalidate() }
}
