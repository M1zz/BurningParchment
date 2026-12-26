//
//  BedtimeIntents.swift
//  BurningParchment
//
//  "불타는 내인생, 몇 시간 남았어?" — 잠들 시각까지 남은 시간을 말로 알려 주고, 그 시각(Date)을 돌려준다.
//  설정은 앱과 위젯이 쓰는 App Group 에서 읽는다(BedtimeManager.init 과 같은 자리).
//
//  "취침 시각 11시로 바꿔 줘" — 설정 화면과 같은 BedtimeManager.updateSettings 로 고친다(위젯 · 알림도 함께).
//  "다음 마감 뭐야" — 지나지 않은 가장 가까운 데드라인을 말하고 돌려준다.
//
//  데드라인은 Siri · Spotlight 가 알아보게 색인한다(iOS 18+). 누르면 그 데드라인이 열린다.
//

import AppIntents
import CoreSpotlight
import CoreTransferable
import Foundation

struct TimeUntilBedtimeIntent: AppIntent {
    static let title = LocalizedStringResource("잠들 시각까지", comment: "Siri: how much time is left until bedtime")
    static let description = IntentDescription(
        LocalizedStringResource("오늘 잠들 시각까지 남은 시간을 알려 줍니다.", comment: "Siri: time until bedtime description")
    )

    func perform() async throws -> some IntentResult & ReturnsValue<Date> & ProvidesDialog {
        let group = UserDefaults(suiteName: "group.com.burningparchment.app")
        let standard = UserDefaults.standard
        let hour = group?.object(forKey: "bedtimeHour") as? Int ?? standard.object(forKey: "bedtimeHour") as? Int ?? 23
        let minute = group?.object(forKey: "bedtimeMinute") as? Int ?? standard.object(forKey: "bedtimeMinute") as? Int ?? 0

        let now = Date()
        let calendar = Calendar.current
        guard var bedtime = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: now) else {
            return .result(value: now, dialog: "")
        }
        // 자정을 넘겨 자는 사람(취침 0~5시)은 다음 날 새벽이 오늘 밤의 잠들 시각이다.
        if hour < 6, bedtime < now, now.timeIntervalSince(bedtime) > 6 * 3600 {
            bedtime = calendar.date(byAdding: .day, value: 1, to: bedtime) ?? bedtime
        }
        let time = bedtime.formatted(date: .omitted, time: .shortened)
        guard bedtime > now else {
            return .result(value: bedtime, dialog: IntentDialog(LocalizedStringResource("잠들 시각(\(time))이 지났어요. 이제 불을 꺼요.", comment: "Siri: bedtime has passed. Argument is the bedtime")))
        }
        let formatter = DateComponentsFormatter()
        formatter.unitsStyle = .full
        formatter.allowedUnits = [.hour, .minute]
        let left = formatter.string(from: bedtime.timeIntervalSince(now)) ?? ""
        return .result(value: bedtime, dialog: IntentDialog(LocalizedStringResource("잠들 시각(\(time))까지 \(left) 남았어요.", comment: "Siri: time left until bedtime. Arguments: bedtime, time left")))
    }
}

/// "취침 시각 11시로 바꿔 줘" — 설정 화면의 취침 시간과 같은 값을 고친다. 분은 화면처럼 5분 단위로 맞춘다.
struct SetBedtimeIntent: AppIntent {
    static let title = LocalizedStringResource("취침 시각 바꾸기", comment: "Siri: change bedtime")
    static let description = IntentDescription(
        LocalizedStringResource("잠들 시각을 바꿉니다. 양피지와 위젯이 새 시각에 맞춰 탑니다.", comment: "Siri: change bedtime description")
    )

    @Parameter(title: LocalizedStringResource("취침 시각", comment: "Siri: bedtime parameter"),
               requestValueDialog: IntentDialog(LocalizedStringResource("몇 시에 잘까요?", comment: "Siri: asks for the new bedtime")))
    var time: Date

    static var parameterSummary: some ParameterSummary {
        Summary("취침 시각을 \(\.$time)로 바꾸기")
    }

    @Dependency private var bedtime: BedtimeManager

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Date> & ProvidesDialog {
        let (hour, minute) = Self.slot(of: time)
        bedtime.updateSettings(wakeHour: bedtime.wakeHour, wakeMinute: bedtime.wakeMinute, bedHour: hour, bedMinute: minute)
        let set = Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: time) ?? time
        let spoken = TimeFormat.short(hour: hour, minute: minute)
        return .result(value: set, dialog: IntentDialog(LocalizedStringResource("취침 시각을 \(spoken)로 바꿨어요.", comment: "Siri: bedtime changed. Argument is the new bedtime")))
    }

    /// 설정 화면의 바퀴와 같은 칸 — 시는 그대로, 분은 가까운 5분. 55분을 넘겨 반올림하면 다음 시로 넘긴다.
    static func slot(of date: Date, calendar: Calendar = .current) -> (hour: Int, minute: Int) {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        let total = (parts.hour ?? 23) * 60 + Int((Double(parts.minute ?? 0) / 5).rounded()) * 5
        return ((total / 60) % 24, total % 60)
    }
}

// MARK: - 데드라인

/// 열어 달라는 데드라인. ContentView 가 데드라인 목록을 열고, 목록이 그 데드라인을 띄운 뒤 비운다.
@MainActor @Observable
final class DeadlineRouter {
    static let shared = DeadlineRouter()
    var deadlineID: UUID?
}

struct DeadlineEntity: AppEntity, Transferable {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(
        name: LocalizedStringResource("데드라인", comment: "Siri/Spotlight: a deadline the user counts down to")
    )
    static let defaultQuery = DeadlineQuery()

    let id: UUID
    let title: String
    let emoji: String
    let targetDate: String

    @Property(title: LocalizedStringResource("마감 시각", comment: "Siri: the deadline's due date"))
    var dueDate: Date

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(emoji) \(title)", subtitle: "\(targetDate)")
    }

    init(_ deadline: Deadline) {
        id = deadline.id
        title = deadline.title
        emoji = deadline.emoji
        targetDate = deadline.targetDateString
        dueDate = deadline.targetDate
    }

    /// 단축어 · 다른 앱으로 넘길 때는 "🎯 제목 — 마감 시각" 한 줄로 준다.
    static var transferRepresentation: some TransferRepresentation {
        ProxyRepresentation { "\($0.emoji) \($0.title) — \($0.targetDate)" }
    }

    /// 앱과 위젯이 함께 쓰는 App Group 에서 바로 읽는다(DeadlineManager.load 와 같은 자리). 가까운 마감부터.
    static func all() -> [DeadlineEntity] {
        stored().map(DeadlineEntity.init)
    }

    /// 아직 지나지 않은 데드라인, 가까운 것부터.
    static func upcoming(at now: Date = Date()) -> [Deadline] {
        stored().filter { !$0.isExpired(at: now) }
    }

    private static func stored() -> [Deadline] {
        guard let data = UserDefaults(suiteName: "group.com.burningparchment.app")?.data(forKey: "shared_deadlines"),
              let deadlines = try? JSONDecoder().decode([Deadline].self, from: data) else { return [] }
        return deadlines.sorted { $0.targetDate < $1.targetDate }
    }

    /// Spotlight 에 싣는 데드라인을 지금 것에 맞춘다. 앱을 열 때와 뒤로 보낼 때 부른다.
    static func reindex() async {
        guard #available(iOS 18.0, *) else { return }
        let index = CSSearchableIndex.default()
        try? await index.deleteAppEntities(ofType: DeadlineEntity.self)
        try? await index.indexAppEntities(all())
    }
}

@available(iOS 18.0, *)
extension DeadlineEntity: IndexedEntity {
    var attributeSet: CSSearchableItemAttributeSet {
        let set = defaultAttributeSet
        set.textContent = title
        return set
    }
}

struct DeadlineQuery: EntityStringQuery {
    func entities(for identifiers: [UUID]) async throws -> [DeadlineEntity] {
        let wanted = Set(identifiers)
        return DeadlineEntity.all().filter { wanted.contains($0.id) }
    }

    func entities(matching string: String) async throws -> [DeadlineEntity] {
        DeadlineEntity.all().filter { $0.title.localizedCaseInsensitiveContains(string) }
    }

    func suggestedEntities() async throws -> [DeadlineEntity] {
        DeadlineEntity.all()
    }
}

/// "다음 마감 뭐야" — 지나지 않은 가장 가까운 데드라인과 남은 시간을 말하고, 그 데드라인을 돌려준다.
struct NextDeadlineIntent: AppIntent {
    static let title = LocalizedStringResource("다음 마감", comment: "Siri: the next upcoming deadline")
    static let description = IntentDescription(
        LocalizedStringResource("가장 가까운 마감과 남은 시간을 알려 줍니다.", comment: "Siri: next deadline description")
    )

    func perform() async throws -> some IntentResult & ReturnsValue<DeadlineEntity?> & ProvidesDialog {
        guard let next = DeadlineEntity.upcoming().first else {
            return .result(value: nil, dialog: IntentDialog(LocalizedStringResource("다가오는 마감이 없어요.", comment: "Siri: no upcoming deadline")))
        }
        let left = next.remainingString()
        let name = "\(next.emoji) \(next.title)"
        return .result(value: DeadlineEntity(next),
                       dialog: IntentDialog(LocalizedStringResource("다음 마감은 \(name)이에요. \(left) 남았어요.", comment: "Siri: next deadline. Arguments: deadline name, time left")))
    }
}

/// 데드라인을 연다. Spotlight · Siri 결과를 누르면 여기로 온다.
struct OpenDeadlineIntent: OpenIntent {
    static let title = LocalizedStringResource("데드라인 열기", comment: "Siri/Spotlight: open a deadline")
    static let description = IntentDescription(
        LocalizedStringResource("데드라인을 열어 마감까지 남은 시간을 봅니다.", comment: "Siri: open deadline description")
    )

    @Parameter(title: LocalizedStringResource("데드라인", comment: "Siri: deadline parameter"),
               description: LocalizedStringResource("열어 볼 데드라인", comment: "Siri: deadline parameter description"))
    var target: DeadlineEntity

    init() {}

    @MainActor
    func perform() async throws -> some IntentResult {
        DeadlineRouter.shared.deadlineID = target.id
        return .result()
    }
}

// MARK: - Siri 문구

struct BurningParchmentShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: TimeUntilBedtimeIntent(),
            phrases: [
                "How long until bedtime in \(.applicationName)",
                "How much time is left in \(.applicationName)",
                "\(.applicationName) time left"
            ],
            shortTitle: "Time Until Bedtime",
            systemImageName: "flame"
        )
        AppShortcut(
            intent: SetBedtimeIntent(),
            phrases: [
                "Set a new bedtime in \(.applicationName)",
                "Change my bedtime in \(.applicationName)",
                "Set bedtime in \(.applicationName)"
            ],
            shortTitle: LocalizedStringResource("취침 시각 바꾸기", comment: "Siri: change bedtime"),
            systemImageName: "moon"
        )
        AppShortcut(
            intent: NextDeadlineIntent(),
            phrases: [
                "When is my next deadline in \(.applicationName)",
                "What’s my next deadline in \(.applicationName)",
                "\(.applicationName) next deadline"
            ],
            shortTitle: LocalizedStringResource("다음 마감", comment: "Siri: the next upcoming deadline"),
            systemImageName: "hourglass"
        )
        AppShortcut(
            intent: OpenDeadlineIntent(),
            phrases: [
                "Show me \(\.$target) in \(.applicationName)",
                "Open \(\.$target) in \(.applicationName)",
                "Show the \(\.$target) deadline in \(.applicationName)"
            ],
            shortTitle: LocalizedStringResource("데드라인 열기", comment: "Siri/Spotlight: open a deadline"),
            systemImageName: "flag"
        )
    }
}
