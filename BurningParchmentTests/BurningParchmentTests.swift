// BurningParchmentTests.swift
// 앱의 핵심 판단(데드라인 진행·회고 분류·처음 온 사람 가르기·퍼널)과 계약(LeeoPreflight)을 지킨다.

import SwiftUI
import XCTest
import LeeoKit
@testable import BurningParchment

final class SpecTests: XCTestCase {
    /// 출시하면 안 되는 계약 문제(페이월 경로 없음·https 아닌 정책 URL 등)가 없어야 한다.
    func testSpecIsReleasable() {
        let issues = LeeoPreflight.audit(BurningParchmentSpec.self)
        XCTAssertTrue(issues.isReleasable, issues.errors.map { "[\($0.code)] \($0.message)" }.joined(separator: "\n"))
    }

    @MainActor
    func testFreeDeadlineLimitComesFromGatePolicy() {
        XCTAssertEqual(StoreManager.freeDeadlineLimit, 1)
    }
}

final class DeadlineTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_000_000)

    func testProgressIsClampedBetweenZeroAndOne() {
        let d = Deadline(title: "t", targetDate: start.addingTimeInterval(100), startDate: start)
        XCTAssertEqual(d.progress(at: start.addingTimeInterval(-50)), 0)
        XCTAssertEqual(d.progress(at: start.addingTimeInterval(50)), 0.5, accuracy: 0.0001)
        XCTAssertEqual(d.progress(at: start.addingTimeInterval(500)), 1)
    }

    func testRemainingAndExpiry() {
        let d = Deadline(title: "t", targetDate: start.addingTimeInterval(100), startDate: start)
        XCTAssertEqual(d.remaining(at: start), 100)
        XCTAssertEqual(d.remaining(at: start.addingTimeInterval(200)), 0)
        XCTAssertFalse(d.isExpired(at: start))
        XCTAssertTrue(d.isExpired(at: start.addingTimeInterval(100)))
    }

    /// 예전 저장 데이터에는 startDate 가 없다 — createdDate 로 채워야 진행률이 그대로다.
    func testDecodingLegacyDataFallsBackToCreatedDate() throws {
        let legacy = """
        {"id":"\(UUID().uuidString)","title":"old","emoji":"🎯","targetDate":200,"createdDate":100}
        """.data(using: .utf8)!
        let d = try JSONDecoder().decode(Deadline.self, from: legacy)
        XCTAssertEqual(d.startDate, d.createdDate)
    }
}

final class ReflectionCategoryTests: XCTestCase {
    func testQuadrants() {
        XCTAssertEqual(ReflectionCategory.from(intent: true, spentTime: true, drift: nil), .forged)
        XCTAssertEqual(ReflectionCategory.from(intent: true, spentTime: false, drift: nil), .missed)
        XCTAssertEqual(ReflectionCategory.from(intent: false, spentTime: false, drift: nil), .scattered)
    }

    /// 의지 없이 시간을 쓴 일은 "그만둘 것"인지 "받아들일 것"인지 골라야 정해진다.
    func testDriftDecidesUnintendedTime() {
        XCTAssertNil(ReflectionCategory.from(intent: false, spentTime: true, drift: nil))
        XCTAssertEqual(ReflectionCategory.from(intent: false, spentTime: true, drift: .stop), .stop)
        XCTAssertEqual(ReflectionCategory.from(intent: false, spentTime: true, drift: .accept), .accept)
    }
}

final class LaunchAudienceTests: XCTestCase {
    private let current = WhatsNewContent.version

    func testFirstLaunchIsNewcomer() {
        let a = LaunchAudience.resolve(launchCount: 1, hasCompletedOnboarding: false, lastSeenWhatsNew: "", current: current)
        XCTAssertEqual(a, .newcomer)
        XCTAssertTrue(a.showsOnboarding)
        XCTAssertFalse(a.showsWhatsNew)
    }

    /// 쓰던 사람도 새 안내를 한 번 본다 — 새 소식을 봤든 안 봤든, 안내를 끝내지 못했든.
    func testEveryoneSeesNewOnboardingOnce() {
        for seen in ["", "1.0", current] {
            let a = LaunchAudience.resolve(launchCount: 40, hasCompletedOnboarding: false,
                                           lastSeenWhatsNew: seen, current: current)
            XCTAssertEqual(a, .returningNeedsOnboarding)
            XCTAssertTrue(a.showsOnboarding)
            XCTAssertFalse(a.showsWhatsNew)
        }
        XCTAssertNotEqual(LaunchAudience.onboardingKey, "hasCompletedOnboarding", "예전 안내를 본 기록으로는 넘어가지 않는다")
    }

    /// 안내를 본 뒤에는 새 소식만 한 번 본다.
    func testAfterOnboardingOnlyWhatsNewOnce() {
        XCTAssertEqual(LaunchAudience.resolve(launchCount: 40, hasCompletedOnboarding: true,
                                              lastSeenWhatsNew: "", current: current), .returningNeedsWhatsNew)
        XCTAssertEqual(LaunchAudience.resolve(launchCount: 41, hasCompletedOnboarding: true,
                                              lastSeenWhatsNew: current, current: current), .returning)
    }
}

final class FunnelTests: XCTestCase {
    private final class Recorder: LeeoAnalytics, @unchecked Sendable {
        var names: [String] = []
        func track(_ event: LeeoEvent) {
            if case .custom(let name, _) = event { names.append(name) }
        }
    }

    override func setUp() { BurningFunnel.resetForTesting() }
    override func tearDown() { BurningFunnel.resetForTesting() }

    /// 단계마다 이벤트는 처음 닿았을 때 한 번만 나간다 — 그래야 이벤트 수가 설치 수다.
    func testEachStageIsSentOnce() {
        let recorder = Recorder()
        XCTAssertTrue(BurningFunnel.firstReflection.reach(analytics: recorder))
        XCTAssertFalse(BurningFunnel.firstReflection.reach(analytics: recorder))
        XCTAssertTrue(BurningFunnel.firstBlowOut.reach(analytics: recorder))
        XCTAssertEqual(recorder.names, ["funnel_first_reflection", "funnel_first_blowout"])
    }
}

/// 인생의 시간 템플릿 — 묻는 말로 만든 구간이 보통의 세어 둔 것과 같은 셈을 하는지
final class LifeTemplateTests: XCTestCase {
    private func template(_ id: String) -> LifeTemplate {
        LifeTemplate.all(myAge: 35, expectancy: 83).first { $0.id == id }!
    }

    /// 35살, 부모님 65살, 1년에 10일 → 남은 해는 18년이지만 남은 날은 180일, 이미 대부분을 보냈다
    func testParentsAreFrontLoaded() {
        let (item, shape) = template("parents").item(["me": 35, "parent": 65, "perYear": 10])
        XCTAssertEqual(shape.pastYears, 35)
        XCTAssertEqual(shape.remainingYears, 18)
        XCTAssertEqual(item.remaining, 180)
        XCTAssertEqual(item.past, 20 * 330 + 15 * 10)
        XCTAssertGreaterThan(Double(item.past) / Double(item.past + item.remaining), 0.9)
    }

    /// 기대 수명을 넘은 나이를 넣어도 음수가 되지 않는다
    func testNoNegativeRemaining() {
        let (item, shape) = template("parents").item(["me": 60, "parent": 95, "perYear": 10])
        XCTAssertEqual(shape.remainingYears, 0)
        XCTAssertEqual(item.remaining, 0)
    }

    /// 여행은 일흔다섯이 넘으면 0 — 남은 해가 많아도 남은 여행은 그 앞에서 끝난다
    func testTravelStopsAtSeventyFive() {
        let (item, _) = template("travel").item(["me": 35, "perYear": 2])
        XCTAssertEqual(item.remaining, 30 * 2 + 10 * 1)
    }

    /// 템플릿마다 마지막 구간은 끝이 열려 있고, 저장 형식은 보통의 세어 둔 것과 같다
    func testTemplatesNormalizeAndRoundTrip() throws {
        for t in LifeTemplate.all(myAge: 35, expectancy: 83) {
            let (item, _) = t.item([:])
            XCTAssertNil(item.phases.last?.untilYear, t.id)
            let data = RemainingItemStore.encode([item])
            XCTAssertEqual(RemainingItemStore.decode(data).first?.remaining, item.remaining, t.id)
        }
    }
}

/// 세 칸 결제 — 권한 래치, 선물 · 팁이 판매 상품과 겹치지 않음, 기존 구매자 유지, 칸별 한도, 창단 후원자.
final class MonetizationTests: XCTestCase {
    private typealias SM = StoreManager
    private let pro = SM.ProductID.pro.rawValue
    private let plus = SM.ProductID.plus.rawValue
    private let proYearly = SM.ProductID.proYearly.rawValue
    private let plusYearly = SM.ProductID.plusYearly.rawValue

    // MARK: 래치

    /// 조회가 비어도(로그아웃 · 초기화 직후) 평생 구매는 내려가지 않는다
    func testLatchSurvivesEmptyLookup() {
        XCTAssertEqual(SM.nextLatch(current: [pro], owned: [], revoked: []), [pro])
        XCTAssertEqual(SM.resolvePlan(owned: [], latched: [pro], marks: [:]), .pro)
    }

    /// 환불을 확인한 것만 내린다
    func testLatchDropsOnlyConfirmedRefund() {
        XCTAssertEqual(SM.nextLatch(current: [pro, plus], owned: [], revoked: [plus]), [pro])
    }

    /// 연 구독은 래치에 적지 않는다 — 끝나면 닫혀야 한다
    func testSubscriptionsAreNotLatched() {
        XCTAssertEqual(SM.nextLatch(current: [], owned: [proYearly, plusYearly, plus], revoked: []), [plus])
    }

    /// 구독 표식은 만료일까지만 연다
    func testSubscriptionMarkExpires() {
        let now = Date()
        XCTAssertEqual(SM.resolvePlan(owned: [], latched: [], marks: [plusYearly: now.addingTimeInterval(60)], now: now), .plus)
        XCTAssertEqual(SM.resolvePlan(owned: [], latched: [], marks: [proYearly: now.addingTimeInterval(-60)], now: now), .free)
    }

    // MARK: 기존 사용자

    /// 예전 '프로' 평생(pro)을 산 사람은 Pro 전체다 — Plus 로 떨어지지 않는다
    func testExistingProBuyerKeepsFullPro() {
        XCTAssertEqual(SM.resolvePlan(owned: [pro], latched: [], marks: [:]), .pro)
        XCTAssertTrue(BurningParchmentSpec.paywall!.entitlementIDs.contains(pro))
    }

    /// Plus 는 Pro 를 열지 않는다
    func testPlusIsNotPro() {
        XCTAssertEqual(SM.resolvePlan(owned: [plus], latched: [], marks: [:]), .plus)
        XCTAssertEqual(SM.resolvePlan(owned: [plusYearly], latched: [], marks: [:]), .plus)
        XCTAssertFalse(BurningParchmentSpec.paywall!.entitlementIDs.contains(plus))
        XCTAssertFalse(BurningParchmentSpec.paywall!.entitlementIDs.contains(plusYearly))
    }

    // MARK: 선물 · 팁

    /// 선물 · 팁 상품은 판매 상품 · 권한 상품 어디에도 없다 — 있으면 산 사람 자신이 열린다
    func testGiftsAndTipsAreNotSoldOrEntitling() {
        let config = BurningParchmentSpec.paywall!
        let sold = Set(config.productIDs).union(config.entitlementIDs)
        let gifts = Set(config.gifts.map(\.productID))
        XCTAssertEqual(gifts, [SM.giftProductID, SM.plusGiftProductID, SM.plusYearlyGiftProductID, SM.proYearlyGiftProductID])
        XCTAssertTrue(sold.isDisjoint(with: gifts))
        XCTAssertTrue(sold.isDisjoint(with: SM.tipProductIDs))
    }

    /// 평생 선물은 판매 중인 평생 상품을, 1년 선물은 판매 중인 연 구독을 연다. Plus 묶음 열쇠는 "<번들>#<여는 상품>" 이다
    func testGiftsGrantSoldProducts() {
        let config = BurningParchmentSpec.paywall!
        for gift in config.gifts {
            let granted = gift.term == .lifetime ? SM.lifetimeProductIDs : SM.subscriptionProductIDs
            XCTAssertTrue(granted.contains(gift.grantsProductID), gift.productID)
            XCTAssertTrue(gift.sellsGifts)
        }
        XCTAssertEqual(config.gifts.map(\.term), [.lifetime, .lifetime, .year, .year])
        XCTAssertEqual(SM.plusGiftPoolKey, "com.burningparchment.app#\(plus)")
        XCTAssertEqual(config.gifts[1].poolKey, SM.plusGiftPoolKey)
    }

    // MARK: 한도

    func testCountLimitsPerPlan() {
        XCTAssertTrue(SM.canAddCount(plan: .free, founder: false, currentCount: 0))
        XCTAssertFalse(SM.canAddCount(plan: .free, founder: false, currentCount: 1))
        XCTAssertTrue(SM.canAddCount(plan: .plus, founder: false, currentCount: 2))
        XCTAssertFalse(SM.canAddCount(plan: .plus, founder: false, currentCount: 3))
        XCTAssertTrue(SM.canAddCount(plan: .pro, founder: false, currentCount: 500))
    }

    func testDeadlineLimitIsFreeOnly() {
        XCTAssertEqual(SM.Plan.free.deadlineLimit, 1)
        XCTAssertNil(SM.Plan.plus.deadlineLimit)
        XCTAssertNil(SM.Plan.pro.deadlineLimit)
    }

    /// 창단 후원자는 무료여도 세어 둔 것을 예전처럼 무제한으로 만든다
    func testFounderCountsAreUnlimited() {
        XCTAssertTrue(SM.canAddCount(plan: .free, founder: true, currentCount: 40))
        XCTAssertTrue(SM.resolveFounder(launchCount: 7, hasSavedCounts: false))
        XCTAssertTrue(SM.resolveFounder(launchCount: 1, hasSavedCounts: true))
        XCTAssertFalse(SM.resolveFounder(launchCount: 1, hasSavedCounts: false))
    }

    /// 한도는 새로 만들 때만 — 이미 있는 것을 고치거나 자유시간은 세지 않는다
    func testLimitAppliesOnlyToNewCounts() {
        let a = RemainingItem.template(pastYears: 30, remainingYears: 40)
        let free = RemainingItem.freeTimeTemplate(pastYears: 30, remainingYears: 40, weeklyMinutes: 0)
        let data = RemainingItemStore.encode([a, free])
        XCTAssertNil(RemainingItemStore.countBeforeAdding(a, in: data))
        XCTAssertNil(RemainingItemStore.countBeforeAdding(free, in: data))
        XCTAssertEqual(RemainingItemStore.countBeforeAdding(.template(pastYears: 1, remainingYears: 1), in: data), 1)
    }
}

/// 함께한 날 남기기 — 하루는 하루, 옛 저장값은 그대로 읽힌다.
final class TogetherDaysTests: XCTestCase {
    func testSameDayKeepsOnceAndUpdatesNote() {
        var item = RemainingItem.template(pastYears: 30, remainingYears: 20)
        let morning = Calendar.current.startOfDay(for: Date()).addingTimeInterval(9 * 3600)
        item.keep(morning, note: "  ")
        item.keep(morning.addingTimeInterval(3600), note: "저녁을 함께 먹었다")
        XCTAssertEqual(item.kept.count, 1)
        XCTAssertEqual(item.kept.first?.note, "저녁을 함께 먹었다")
        XCTAssertTrue(item.hasMoment(on: morning))

        item.keep(morning.addingTimeInterval(-86_400), note: nil)
        XCTAssertEqual(item.kept.count, 2)
        XCTAssertGreaterThan(item.kept[0].date, item.kept[1].date)  // 최근 것이 앞

        item.forget(item.kept[0].id)
        XCTAssertEqual(item.kept.count, 1)
    }

    /// 이 기능 전에 저장한 세어 둔 것(moments 가 없는 JSON)도 그대로 읽힌다.
    func testOldSavedItemsStillDecode() throws {
        let old = RemainingItem.template(pastYears: 30, remainingYears: 20)
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode([old])) as? [[String: Any]])
        json[0].removeValue(forKey: "moments")
        let items = RemainingItemStore.decode(try JSONSerialization.data(withJSONObject: json))
        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(items.first?.kept.count, 0)
    }
}

final class LifeRhythmTests: XCTestCase {
    private var cal: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; return c }
    private func day(_ y: Int, _ m: Int, _ d: Int) -> Date { cal.date(from: DateComponents(year: y, month: m, day: d))! }

    func testEveryMomentHasItsOwnRhythm() {
        let rhythms = LifeMoment.allCases.map(\.rhythm)
        XCTAssertEqual(Set(rhythms).count, rhythms.count)
    }

    func testLeapDayOnlyInLeapYears() {
        let c = LifeCounter(birthday: day(1990, 1, 1), lifeEnd: day(2073, 1, 1), calendar: cal)
        // 2000 · 2004 · 2008 · 2012 · 2016 · 2020
        XCTAssertEqual(c.count(.leapDay, from: day(2000, 1, 1), to: day(2021, 1, 1)), 6)
        XCTAssertEqual(c.next(.leapDay, after: day(2025, 3, 1)), day(2028, 2, 29))
    }

    func testSeasonsAndMorningsAndHalley() {
        let c = LifeCounter(birthday: day(1990, 1, 1), lifeEnd: day(2073, 1, 1), calendar: cal)
        XCTAssertEqual(c.count(.season, from: day(2025, 1, 1), to: day(2026, 1, 1)), 4)
        XCTAssertEqual(c.count(.morning, from: day(2025, 1, 1), to: day(2026, 1, 1)), 365)
        XCTAssertEqual(c.count(.halley, from: day(1990, 1, 1), to: day(2073, 1, 1)), 1)
        XCTAssertEqual(c.next(.halley, after: day(2026, 11, 8)), day(2061, 7, 28))
    }

    func testEachMomentBurnsOverItsOwnCycle() {
        let c = LifeCounter(birthday: day(1990, 5, 10), lifeEnd: day(2073, 1, 1), calendar: cal)
        let now = day(2026, 11, 8).addingTimeInterval(6 * 3600)
        XCTAssertEqual(c.cycle(.morning, at: now)?.duration, 86_400)
        XCTAssertEqual(c.cycle(.weekend, at: now)?.duration, 7 * 86_400)
        XCTAssertEqual(c.cycle(.season, at: now), DateInterval(start: day(2026, 9, 1), end: day(2026, 12, 1)))
        XCTAssertEqual(c.cycle(.birthday, at: now), DateInterval(start: day(2026, 5, 10), end: day(2027, 5, 10)))
        XCTAssertEqual(c.cycle(.leapDay, at: now), DateInterval(start: day(2024, 2, 29), end: day(2028, 2, 29)))
        XCTAssertEqual(c.cycle(.halley, at: now), DateInterval(start: day(1986, 2, 9), end: day(2061, 7, 28)))
        for m in LifeMoment.allCases {
            let i = c.cycle(m, at: now)
            XCTAssertNotNil(i, m.rawValue)
            XCTAssertTrue(i!.contains(now), m.rawValue)
        }
    }

    func testTimeLeftPageComesLast() {
        XCTAssertEqual(PeriodType.pageOrder.last, .freeTime)
    }
}

/// Plus 로 파는 "불타는 자유시간" 은 고르지 않아도 먼저 보인다. 평생만 세던 사람은 보던 화면 그대로다.
final class FreeTimeScopeTests: XCTestCase {
    func testWeekComesFirstUnlessOnlyLifeWasCounted() {
        XCTAssertEqual(FreeTimeScope.initial(hasLifeCount: false, hasBlocks: false), .week)
        XCTAssertEqual(FreeTimeScope.initial(hasLifeCount: false, hasBlocks: true), .week)
        XCTAssertEqual(FreeTimeScope.initial(hasLifeCount: true, hasBlocks: true), .week)
        XCTAssertEqual(FreeTimeScope.initial(hasLifeCount: true, hasBlocks: false), .life)
    }
}

/// 남은 인생 위젯 — 얼마나 탔는지와 남은 해 · 달, 앱이 적은 것을 위젯이 그대로 읽는지.
final class LifeSpanTests: XCTestCase {
    private var cal: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        c.locale = Locale(identifier: "ko_KR")
        return c
    }
    private func day(_ y: Int, _ m: Int, _ d: Int) -> Date { cal.date(from: DateComponents(year: y, month: m, day: d))! }

    func testBurnsFromBirthToExpectancy() {
        let span = LifeSpan(birthday: day(1980, 1, 1), expectancy: 80)
        XCTAssertEqual(span.progress(at: day(1980, 1, 1), calendar: cal), 0)
        XCTAssertEqual(span.burnedPercent(at: day(2020, 1, 1), calendar: cal), 50)
        XCTAssertEqual(span.progress(at: day(2060, 1, 1), calendar: cal), 1)
        XCTAssertEqual(span.progress(at: day(2070, 1, 1), calendar: cal), 1)
        XCTAssertEqual(LifeSpan(birthday: day(1980, 1, 1), expectancy: 0).progress(at: day(1980, 1, 1), calendar: cal), 1)
    }

    func testRemainingTextCountsYearsAndMonthsThenDays() {
        let span = LifeSpan(birthday: day(1980, 1, 1), expectancy: 80)
        XCTAssertEqual(span.remainingText(at: day(2020, 2, 1), style: .full, calendar: cal), "39년 11개월")
        XCTAssertEqual(span.remainingText(at: day(2059, 12, 22), style: .full, calendar: cal), "10일")
    }

    func testWidgetReadsWhatTheAppWrote() throws {
        let name = "LifeSpanTests"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        XCTAssertEqual(LifeWidgetData.load(from: defaults), LifeWidgetData(span: nil, isPro: false))
        let data = LifeWidgetData(span: LifeSpan(birthday: day(1990, 5, 10), expectancy: 83), isPro: true)
        data.save(to: defaults)
        XCTAssertEqual(LifeWidgetData.load(from: defaults), data)
    }
}

final class AshMorningTests: XCTestCase {
    private var cal: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; return c }
    private func day(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0) -> Date { cal.date(from: DateComponents(year: y, month: m, day: d, hour: h))! }

    private func decide(_ days: [Date], swept: Date? = nil, firstSeen: Date, lastShown: Date? = nil,
                        lastBlown: Date? = nil, kept: Int = 0, now: Date) -> AshMorning? {
        AshMorning.decide(reflectionDays: days, sweptUntil: swept, firstSeen: firstSeen, lastShown: lastShown,
                          lastBlownShown: lastBlown, keptShownCount: kept, now: now, calendar: cal)
    }

    func testKeptYesterdayShowsAshOnlyFirstFewTimes() {
        let now = day(2026, 11, 8, 8)
        XCTAssertEqual(decide([day(2026, 11, 7, 22)], firstSeen: day(2026, 11, 1), now: now), .kept)
        XCTAssertNil(decide([day(2026, 11, 7, 22)], firstSeen: day(2026, 11, 1), kept: 3, now: now))
    }

    func testUnkeptDaysBlowAway() {
        let now = day(2026, 11, 8, 8)
        // 4일에 남기고 5 · 6 · 7일은 남기지 않았다
        XCTAssertEqual(decide([day(2026, 11, 4, 22)], firstSeen: day(2026, 11, 1), now: now),
                       .blown(start: day(2026, 11, 5), end: day(2026, 11, 7), days: 3))
        // 한 번도 남기지 않은 새 사용자는 처음 연 날부터 센다
        XCTAssertEqual(decide([], firstSeen: day(2026, 11, 7), now: now),
                       .blown(start: day(2026, 11, 7), end: day(2026, 11, 7), days: 1))
        // 처음 연 날 당일에는 아무것도 없다
        XCTAssertNil(decide([], firstSeen: day(2026, 11, 8), now: now))
    }

    func testBlownIsOnlySometimesAndOncePerDay() {
        let now = day(2026, 11, 8, 8)
        XCTAssertNil(decide([], firstSeen: day(2026, 11, 1), lastBlown: day(2026, 11, 6), now: now))
        XCTAssertNotNil(decide([], firstSeen: day(2026, 11, 1), lastBlown: day(2026, 11, 5), now: now))
        XCTAssertNil(decide([], firstSeen: day(2026, 11, 1), lastShown: day(2026, 11, 8, 7), now: now))
        // 이미 날아간 날(정리됨)은 다시 날리지 않는다
        XCTAssertNil(decide([], swept: day(2026, 11, 7), firstSeen: day(2026, 11, 1), now: now))
    }
}

/// Siri 로 바꾼 취침 시각이 설정 화면의 바퀴와 같은 칸(시 · 5분 단위)에 떨어지는지.
final class SetBedtimeSlotTests: XCTestCase {
    private func at(_ hour: Int, _ minute: Int) -> Date {
        Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: hour, minute: minute))!
    }

    func testMinutesSnapToFiveMinuteWheel() {
        XCTAssertTrue(SetBedtimeIntent.slot(of: at(23, 0)) == (23, 0))
        XCTAssertTrue(SetBedtimeIntent.slot(of: at(22, 32)) == (22, 30))
        XCTAssertTrue(SetBedtimeIntent.slot(of: at(22, 33)) == (22, 35))
    }

    func testRoundingPastMidnightWraps() {
        XCTAssertTrue(SetBedtimeIntent.slot(of: at(23, 58)) == (0, 0))
        XCTAssertTrue(SetBedtimeIntent.slot(of: at(0, 58)) == (1, 0))
    }
}

/// 지운 데드라인은 앱을 다시 켜도 돌아오지 않는다.
final class DeadlineDeletionTests: XCTestCase {
    private let shared = UserDefaults(suiteName: "group.com.burningparchment.app")
    private var saved: Data?

    override func setUp() { saved = shared?.data(forKey: "shared_deadlines") }
    override func tearDown() { shared?.set(saved, forKey: "shared_deadlines") }

    func testDeletedDeadlineStaysDeletedAfterRelaunch() {
        let manager = DeadlineManager()
        let deadline = Deadline(title: "지울 데드라인", targetDate: Date().addingTimeInterval(86_400))
        manager.add(deadline)
        XCTAssertTrue(DeadlineManager().deadlines.contains { $0.id == deadline.id })

        manager.delete(id: deadline.id)
        XCTAssertFalse(manager.deadlines.contains { $0.id == deadline.id })
        XCTAssertFalse(DeadlineManager().deadlines.contains { $0.id == deadline.id })
    }
}

/// 남은 '인생의 시간' 수가 하나일 때 단수로 읽힌다 (QA: '1 Times of my life left').
final class PluralTests: XCTestCase {
    func testOneTimeLeftIsSingular() throws {
        func left(_ count: Int, _ language: String) throws -> String {
            let path = try XCTUnwrap(Bundle.main.path(forResource: language, ofType: "lproj"))
            return String(localized: "인생의 시간 \(count)개 남았어요", bundle: try XCTUnwrap(Bundle(path: path)),
                          locale: Locale(identifier: language))
        }
        XCTAssertEqual(try left(1, "en"), "1 Time of my life left")
        XCTAssertEqual(try left(2, "en"), "2 Times of my life left")
    }
}

final class BurnPictureTests: XCTestCase {
    @MainActor
    private func image(_ view: some View, _ direction: LayoutDirection) throws -> Data {
        let renderer = ImageRenderer(content: view.frame(width: 200, height: 220).environment(\.layoutDirection, direction))
        return try XCTUnwrap(renderer.uiImage?.pngData())
    }

    /// 오른쪽부터 쓰는 화면에서 도형만 좌우가 뒤집혀 탄 자리와 불꽃이 갈라지지 않는다.
    @MainActor
    func testBurntPaperLooksTheSameInRightToLeftLanguages() throws {
        let shape = DiagonalBurnShape(progress: 0.4, phase: 1).fill(.brown)
        XCTAssertNotEqual(try image(shape, .rightToLeft), try image(shape, .leftToRight), "도형은 그냥 두면 뒤집힌다")
        XCTAssertEqual(try image(shape.burnPicture(), .rightToLeft), try image(shape.burnPicture(), .leftToRight))

        let scrap = FragmentScrapView(burnProgress: 0.4, edgePhase: 1)
        XCTAssertEqual(try image(scrap, .rightToLeft), try image(scrap, .leftToRight))
    }
}

// MARK: - 이어 붙인 밤

final class NightSheetTests: XCTestCase {
    private let cal = Calendar.current

    private func bed(_ day: Int, hour: Int = 23, month: Int = 12) -> Date {
        cal.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour))!
    }

    private func kept(_ bed: Date) -> ParchmentFragment {
        ParchmentFragment(bedtimeDate: bed, burnProgress: 0.96, remainingSeconds: 600, edgePhase: 1)
    }

    func testNightsBecomeKeptBlankAndTonight() {
        let sheet = NightSheet(month: bed(23), fragments: [kept(bed(20)), .fellAsleep(bedtimeDate: bed(21))],
                               tonight: bed(23, hour: 0))
        XCTAssertEqual(sheet.cell(of: 20), .kept)
        XCTAssertEqual(sheet.cell(of: 21), .smoked)
        XCTAssertEqual(sheet.cell(of: 22), .blank)
        XCTAssertEqual(sheet.cell(of: 23), .tonight)
        XCTAssertEqual(sheet.cell(of: 24), .blank)
        XCTAssertEqual(sheet.keptCount, 2)
    }

    /// 앱을 쓰기 전의 날을 놓친 밤으로 태우지 않는다
    func testDaysBeforeTheFirstPieceAreNotBurnt() {
        let sheet = NightSheet(month: bed(23), fragments: [kept(bed(20))], tonight: bed(23, hour: 0))
        XCTAssertEqual(sheet.cell(of: 1), .outside)
        XCTAssertEqual(sheet.cell(of: 19), .outside)
    }

    /// 새벽에 잠드는 사람의 조각은 전날 자리에 붙는다 — 달이 바뀌는 밤도
    func testBedtimeAfterMidnightBelongsToTheNightBefore() {
        let sheet = NightSheet(month: bed(15, month: 11), fragments: [kept(bed(1, hour: 1))], tonight: bed(5, hour: 0))
        XCTAssertEqual(sheet.cell(of: 30), .kept)
    }

    /// 어느 달, 어느 방향이든 날마다 제 칸이 하나씩 있다
    func testEveryDayHasItsOwnCell() {
        for month in 1...12 {
            for mirrored in [false, true] {
                let sheet = NightSheet(month: bed(1, month: month), fragments: [], tonight: bed(1, month: month), mirrored: mirrored)
                let slots = (1...sheet.dayCount).map(sheet.index(of:))
                XCTAssertEqual(Set(slots).count, sheet.dayCount)
                XCTAssertEqual(sheet.cells.count % 7, 0)
                XCTAssertTrue(slots.allSatisfy(sheet.cells.indices.contains))
                XCTAssertEqual(slots[0] / 7, 0)
            }
        }
    }
}

// MARK: - 요즘 어떤가

final class NightWeekTests: XCTestCase {
    private let cal = Calendar.current

    private func week(_ days: [Int], tonight: Int = 23) -> NightWeek? {
        // 0 이하의 날은 지난달로 넘어간다
        func bed(_ d: Int) -> Date { cal.date(from: DateComponents(year: 2026, month: 12, day: d, hour: 23))! }
        let pieces = days.map { ParchmentFragment(bedtimeDate: bed($0), burnProgress: 0.96, remainingSeconds: 600, edgePhase: 1) }
        return NightWeek(fragments: pieces, nights: [], tonight: cal.startOfDay(for: bed(tonight)))
    }

    /// 오늘 밤은 아직 오지 않았으니 못한 밤으로 세지 않는다
    func testTonightCountsOnlyOnceTheFireIsOut() {
        let before = week([9, 20, 21, 22])!
        XCTAssertEqual([before.kept, before.streak], [3, 3])
        XCTAssertEqual(before.cells.last, .tonight)
        let after = week([9, 20, 21, 22, 23])!
        XCTAssertEqual([after.kept, after.streak], [4, 4])
        XCTAssertEqual(after.cells.last, .kept)
    }

    /// 그 전 이레를 다 쓴 사람에게만 견준다
    func testComparesOnlyWithAWeekThatWasLived() {
        XCTAssertNil(week([10, 20, 21])!.previous)
        let w = week([9, 16, 18, 20, 22])!
        XCTAssertEqual(w.kept, 4)
        XCTAssertEqual(w.previous, 1)
        XCTAssertFalse(week([20, 21])!.isFull)
        XCTAssertNil(week([]))
    }

    /// 이레에 다섯 번 지킨 사람에게 "3일째" 라고 줄여 말하지 않는다
    func testMessagePicksTheMostEncouragingLine() {
        XCTAssertEqual(week([9, 10, 11, 12, 13, 14, 17, 18, 20, 21, 22])!.message, String(localized: "최근 7일 중 \(5)번 지켰어요"))
        XCTAssertEqual(week([20, 21, 22])!.message, String(localized: "\(3)일째 이어 붙이는 중이에요"))
        XCTAssertEqual(week([9, 21, 22])!.message, String(localized: "그 전 7일보다 \(1)번 더 지켰어요"))
        XCTAssertEqual(week([5])!.message, String(localized: "오늘 밤 한 조각부터 다시 시작해요"))
    }

    /// 불을 끄기 전에는 오늘 밤을 더한 날수를 미리 보여 준다
    func testInvitationCountsTonightIn() {
        XCTAssertEqual(week([20, 21, 22])!.invitation, String(localized: "오늘 밤까지 붙이면 \(4)일째예요"))
        XCTAssertEqual(week([9, 20, 21, 22, 23])!.arrival, String(localized: "\(4)일째 이어 붙이는 중이에요"))
        XCTAssertEqual(week([20, 22])!.invitation, String(localized: "불을 끄면 오늘 밤 조각이 여기 붙어요"))
    }

    func testMonthIsComparedUpToTheSameDay() {
        // 11월 1 · 2 · 28일, 12월 1 · 2 · 3일. 22일까지만 견주므로 11월은 둘
        XCTAssertEqual(week([-29, -28, -2, 1, 2, 3])!.monthGain, 1)
        XCTAssertNil(week([-20, 1, 2, 3])!.monthGain)
    }
}

// MARK: - 위로

final class ComfortTests: XCTestCase {
    /// 그날 밤에는 같은 말, 다음 날에는 다른 말
    func testEachNightHasItsOwnLine() {
        let cal = Calendar.current
        let day = cal.date(from: DateComponents(year: 2026, month: 12, day: 28))!
        let week = (0..<7).map { Comfort.line(for: cal.date(byAdding: .day, value: $0, to: day)!) }
        XCTAssertEqual(Set(week).count, 7)
        XCTAssertEqual(Comfort.line(for: day), Comfort.line(for: day.addingTimeInterval(3600)))
    }
}

// MARK: - 통한 약속

final class NightReportTests: XCTestCase {
    private let cal = Calendar.current
    private func bed(_ d: Int) -> Date { cal.date(from: DateComponents(year: 2026, month: 12, day: d, hour: 23))! }

    private func late(_ d: Int) -> NightRecord {
        var n = NightRecord(bedtimeDate: bed(d), wakeDate: bed(d).addingTimeInterval(8 * 3600))
        n.outcome = .reported
        n.charredSeconds = 2700
        return n
    }

    /// 약속은 다음 날 밤으로 가르고, 어땠는지 모르는 밤은 세지 않는다
    func testPromiseIsJudgedByTheNextNight() {
        let excuses = [1, 3, 5, 7].map { BedtimeExcuse(date: bed($0), reason: "", nextAction: "폰을 거실에", snag: .phone) }
        let kept = [2, 6].map { ParchmentFragment(bedtimeDate: bed($0), burnProgress: 0.96, remainingSeconds: 600, edgePhase: 1) }
        let report = NightReport(records: [1, 3, 4, 5, 7].map(late), excuses: excuses, fragments: kept)
        XCTAssertEqual(report.promises, [.init(text: "폰을 거실에", tried: 3, kept: 2)])
        XCTAssertEqual(report.snags, [.init(snag: .phone, count: 4)])
        XCTAssertFalse(report.isReady)
    }

    /// 한 번 통한 것이 여러 번 해 본 것보다 앞에 서지 않는다
    func testOneLuckyNightDoesNotComeFirst() {
        let lucky = [BedtimeExcuse(date: bed(10), reason: "", nextAction: "한 번", snag: .work)]
        let tried = [1, 3, 5].map { BedtimeExcuse(date: bed($0), reason: "", nextAction: "세 번", snag: .phone) }
        let kept = [2, 4, 11].map { ParchmentFragment(bedtimeDate: bed($0), burnProgress: 0.96, remainingSeconds: 600, edgePhase: 1) }
        let report = NightReport(records: [1, 3, 5, 6, 10].map(late), excuses: lucky + tried, fragments: kept)
        XCTAssertEqual(report.promises.map(\.text), ["세 번", "한 번"])
        XCTAssertFalse(report.promises[1].isTelling)
    }

    func testSampleIsReadyToShow() {
        XCTAssertTrue(NightReport.sample.isReady)
        XCTAssertTrue(NightReport(snags: [], promises: []).snags.isEmpty)
    }
}

// MARK: - 넘겨 탄 밤

final class NightLoopTests: XCTestCase {
    private let cal = Calendar.current

    private func bed(_ day: Int, hour: Int = 23) -> Date {
        cal.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))!
    }

    private func plan(now: Date, promise: String? = nil, isOut: Bool = false) -> [NightNotice] {
        NightNotice.plan(bedDate: bed(23), now: now, promise: promise, lateSeconds: 47 * 60, isOut: isOut)
    }

    func testEveningCallsThreeTimesAndKeepsGoingForThreeNights() {
        let notices = plan(now: bed(23, hour: 12))
        XCTAssertEqual(Set(notices.map(\.id)), Set(NightNotice.allIDs))
        XCTAssertEqual(notices.first { $0.id == NightNotice.overID }?.date, bed(23).addingTimeInterval(600))
        XCTAssertEqual(notices.filter(\.isQuiet).map(\.id), [NightNotice.overID])
    }

    /// 어젯밤의 약속은 오늘 밤 알림에만 실린다
    func testPromiseComesBackOnlyTonight() {
        let notices = plan(now: bed(23, hour: 12), promise: "폰을 거실에")
        XCTAssertTrue(notices.first { $0.id == NightNotice.hourID }!.body.hasPrefix("폰을 거실에\n"))
        XCTAssertFalse(notices.first { $0.id == NightNotice.hourID(night: 1) }!.body.contains("폰을 거실에"))
    }

    func testNothingMoreTonightOnceTheFireIsOut() {
        let ids = plan(now: bed(23).addingTimeInterval(-1700), isOut: true).map(\.id)
        XCTAssertEqual(ids, [NightNotice.hourID(night: 1), NightNotice.hourID(night: 2)])
    }

    /// 답한 밤만 구멍에 시간이 남고, 10분 안쪽은 제시간이다
    func testSheetCountsOnlyAnsweredLateNights() {
        func night(_ day: Int, late: TimeInterval?) -> NightRecord {
            var n = NightRecord(bedtimeDate: bed(day), wakeDate: bed(day).addingTimeInterval(8 * 3600))
            n.outcome = late == nil ? .unanswered : .reported
            n.charredSeconds = late.map { n.lateSeconds(sleptAt: n.bedtimeDate.addingTimeInterval($0)) } ?? 0
            return n
        }
        let sheet = NightSheet(month: bed(23), fragments: [], nights: [night(20, late: 2820), night(21, late: 300)],
                               tonight: bed(23, hour: 0))
        XCTAssertEqual(sheet.cell(of: 20), .late)
        XCTAssertEqual(sheet.lateSeconds, 2820)
        XCTAssertEqual(sheet.late.keys.sorted(), [20])
        XCTAssertEqual(sheet.cell(of: 19), .outside)
        XCTAssertEqual(sheet.cell(of: 22), .blank, "어땠는지 모르는 밤은 태우지 않는다")
    }

    /// 불 끄는 걸 잊고 잠든 밤은 새벽에 열어도 타 있지 않다
    func testFireGoesOutAloneForThoseWhoFellAsleep() {
        var n = NightRecord(bedtimeDate: bed(20), wakeDate: bed(20).addingTimeInterval(8 * 3600))
        let dawn = bed(20).addingTimeInterval(7 * 3600)
        XCTAssertTrue(n.wentOutAlone(now: dawn))
        XCTAssertEqual(n.liveBurnProgress(now: dawn), 0)
        XCTAssertFalse(n.hasAwakeTrace)

        // 한 시간을 깨어 있다 잠들었으면 거기까지만 타 있다
        n.lastAwakeAt = bed(20).addingTimeInterval(3600)
        XCTAssertEqual(n.liveBurnProgress(now: dawn), 1.0 / 8, accuracy: 0.001)
        XCTAssertTrue(n.hasAwakeTrace)

        // 아직 깨어 있을 만한 때에는 그대로 탄다
        XCTAssertFalse(n.wentOutAlone(now: bed(20).addingTimeInterval(7200)))
        XCTAssertEqual(n.liveBurnProgress(now: bed(20).addingTimeInterval(7200)), 0.25, accuracy: 0.001)
    }

    /// 자다 깨서 연 것을 늦게 잔 것으로 짐작하지 않는다
    func testWakingAtDawnIsNotSuggestedAsBedtime() {
        let manager = NightManager()
        let start = cal.date(from: DateComponents(year: 2031, month: 1, day: 1, hour: 23))!
        let night = DateInterval(start: start, duration: 8 * 3600)
        manager.noteAwake(in: night, at: start.addingTimeInterval(40 * 60))
        manager.noteAwake(in: night, at: start.addingTimeInterval(6 * 3600))
        XCTAssertEqual(manager.record(forBedtime: start)?.suggestedSleepAt, start.addingTimeInterval(40 * 60))
    }

    func testAnswersFromOlderVersionsStillOpen() throws {
        let old = #"{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","date":0,"reason":"영상","nextAction":"","createdAt":0}"#
        XCTAssertNil(try JSONDecoder().decode(BedtimeExcuse.self, from: Data(old.utf8)).snag)
    }
}

// MARK: - 앱을 열지 않고 불 끄기 · 잠든 시각 짐작

final class TonightFireTests: XCTestCase {
    private let cal = Calendar.current

    private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        cal.date(from: DateComponents(year: 2031, month: 3, day: day, hour: hour, minute: minute))!
    }

    private func schedule(bed: (Int, Int)) throws -> UserDefaults {
        let name = "tonight-fire-\(UUID().uuidString)"
        let d = try XCTUnwrap(UserDefaults(suiteName: name))
        addTeardownBlock { UserDefaults.standard.removePersistentDomain(forName: name) }
        d.set(7, forKey: "wakeHour"); d.set(0, forKey: "wakeMinute")
        d.set(bed.0, forKey: "bedtimeHour"); d.set(bed.1, forKey: "bedtimeMinute")
        return d
    }

    /// 1시 10분에 자는 사람은 12시 40분부터 끌 수 있다. 자정을 넘겨도 아직 어제의 하루다.
    func testLateSleeperCanPutOutAfterMidnight() throws {
        let d = try schedule(bed: (1, 10))
        let day = try XCTUnwrap(TonightFire.day(at: at(6, 0, 40), defaults: d))
        XCTAssertEqual(day.wake, at(5, 7))
        XCTAssertEqual(day.bed, at(6, 1, 10))
        XCTAssertTrue(day.canPutOut(at: at(6, 0, 40)))
        XCTAssertFalse(day.canPutOut(at: at(6, 0, 39)))
        XCTAssertTrue(day.canPutOut(at: at(6, 1, 30)), "취침 뒤 알림에서 눌러도 꺼진다")
        XCTAssertFalse(day.canPutOut(at: at(6, 6)), "아침에 남은 알림을 눌러도 아무 일이 없다")
    }

    func testEveningSleeper() throws {
        let d = try schedule(bed: (23, 0))
        let day = try XCTUnwrap(TonightFire.day(at: at(5, 22, 30), defaults: d))
        XCTAssertEqual(day.bed, at(5, 23))
        XCTAssertEqual(day.nextWake, at(6, 7))
        XCTAssertTrue(day.canPutOut(at: at(5, 22, 30)))
        XCTAssertFalse(day.canPutOut(at: at(5, 12)))
    }

    /// 밖에서 끈 조각을, 켜져 있던 앱의 옛 목록이 덮어 지우지 않는다
    func testPieceFromWidgetSurvivesOpenApp() throws {
        let d = try schedule(bed: (23, 0))
        let openApp = FragmentManager()
        let day = try XCTUnwrap(TonightFire.day(at: at(5, 22, 45), defaults: d))
        TonightFire.record(day, at: at(5, 22, 45))
        openApp.add(.fellAsleep(bedtimeDate: at(4, 23)))
        defer { openApp.fragments.filter { $0.bedtimeDate >= at(4, 0) }.forEach(openApp.delete) }
        let piece = try XCTUnwrap(FragmentManager().fragment(forBedtime: day.bed))
        XCTAssertEqual(piece.remainingSeconds, 900)
        XCTAssertNotNil(FragmentManager().fragment(forBedtime: at(4, 23)))
    }

    /// 취침 뒤에 끄면 조각이 아니라 내일의 양피지가 멈춘 자리로 남는다
    func testAfterBedtimeStopsTomorrow() throws {
        let d = try schedule(bed: (23, 0))
        let day = try XCTUnwrap(TonightFire.day(at: at(9, 23, 20), defaults: d))
        TonightFire.record(day, at: at(9, 23, 20))
        XCTAssertEqual(NightManager().record(forBedtime: day.bed)?.extinguishedAt, at(9, 23, 20))
        XCTAssertNil(FragmentManager().fragment(forBedtime: day.bed))
    }
}

final class SleepMotionTests: XCTestCase {
    private let bed = Calendar.current.date(from: DateComponents(year: 2031, month: 3, day: 5, hour: 23))!
    private var night: DateInterval { DateInterval(start: bed, duration: 8 * 3600) }

    /// 취침 시각에서 몇 분 뒤인지, 그때부터 가만히 있는지
    private func onset(_ samples: [(Double, Bool)]) -> Double? {
        SleepMotion.onset(samples: samples.map { .init(start: bed.addingTimeInterval($0.0 * 60), isStill: $0.1) },
                          night: night, end: night.end).map { $0.timeIntervalSince(bed) / 60 }
    }

    func testPhonePutDownLate() { XCTAssertEqual(onset([(-60, false), (47, true)]), 47) }

    func testWakingAtDawnDoesNotMoveIt() {
        XCTAssertEqual(onset([(-30, false), (20, true), (240, false), (245, true)]), 20)
    }

    /// 초저녁에 책상에 두었던 것은 잠든 것이 아니다
    func testEveningOnTheDeskIsNotSleep() {
        XCTAssertEqual(onset([(-180, true), (-5, false), (65, true)]), 65)
        XCTAssertEqual(onset([(-180, true), (30, false), (65, true)]), 65)
    }

    func testWentToBedEarly() { XCTAssertEqual(onset([(-90, false), (-40, true)]), -40) }

    func testNoRecordsNoGuess() {
        XCTAssertNil(onset([]))
        XCTAssertNil(onset([(0, false)]))
    }
}
