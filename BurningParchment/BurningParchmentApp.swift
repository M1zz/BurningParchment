// BurningParchmentApp.swift
// 취침시간 카운트다운 앱 - 불타는 양피지
// 밤 9시 이후 취침시간까지 남은 시간을 양피지가 타들어가는 효과로 보여줍니다.

import SwiftUI
import AppIntents
import LeeoKit

@main
struct BurningParchmentApp: App {
    @StateObject private var bedtimeManager: BedtimeManager
    @StateObject private var deadlineManager   = DeadlineManager()
    @StateObject private var reflectionManager = ReflectionManager()
    @StateObject private var excuseManager     = BedtimeExcuseManager()
    @StateObject private var storeManager      = StoreManager()
    @StateObject private var fragmentManager   = FragmentManager()
    @StateObject private var nightManager      = NightManager()
    @StateObject private var freeTimeManager   = FreeTimeManager()

    // 테마는 화면 전체에 걸리는 설정이라 최상위에서 읽어 Scene 에 그대로 건다.
    @AppStorage(AppTheme.storageKey) private var appThemeRaw = AppTheme.system.rawValue
    private var appTheme: AppTheme { AppTheme(rawValue: appThemeRaw) ?? .system }
    // 양피지·불꽃 테마도 여기서 프로 여부를 반영해 한 번만 정하고 아래로 흘려보낸다.
    @AppStorage(ParchmentStyle.storageKey) private var parchmentStyleRaw = ParchmentStyle.classic.rawValue
    @AppStorage(FlameKind.storageKey) private var flameKindRaw = FlameKind.classic.rawValue
    @AppStorage(FlameSize.storageKey) private var flameSizeRaw = FlameSize.small.rawValue

    init() {
        // 계약(BurningParchmentSpec)에 선언한 것을 전부 켠다 —
        // 사용량 기록·분석 싱크·MetricKit 크래시 진단·사용현황 스냅샷, DEBUG 에선 프리플라이트 감사까지.
        LeeoKit.bootstrap(BurningParchmentSpec.self)
        // 새 디자인이 기본이다. 설정 ▸ 앞으로 만들 기능의 스위치를 끄면 예전 화면으로 돌아가고, 직접 끈 값이 이 기본값보다 먼저다.
        UserDefaults.standard.register(defaults: [LeeoPreview.key("design.new"): true])
        // 크래시 루프 가드와 원격 스위치. 매니저들(@StateObject)은 body 가 처음 그려질 때 만들어지므로
        // 여기서 정한 세이프 모드가 그 시작 작업에 닿는다.
        AppLaunch.begin()
        BurningFunnel.installed.reach()
        BurningTips.configure()
        FireNotice.shared.register()
        #if DEBUG
        Self.assertSpecIsReleasable()
        DebugLaunch.applyOverrides()
        #endif
        // Siri 의 '취침 시각 바꾸기' 가 화면과 같은 매니저를 고치게 한다 (→ BedtimeIntents.swift)
        let bedtime = BedtimeManager()
        _bedtimeManager = StateObject(wrappedValue: bedtime)
        AppDependencyManager.shared.add(dependency: bedtime)
    }

    #if DEBUG
    /// 부트스트랩의 감사는 콘솔에 찍기만 해서 지나치기 쉽다. 출시하면 안 되는 문제(error)가 있으면
    /// 개발 중 실행을 바로 멈춰 세운다. (같은 검사를 BurningParchmentTests 도 지킨다)
    private static func assertSpecIsReleasable() {
        let issues = LeeoPreflight.audit(BurningParchmentSpec.self)
        for issue in issues.errors {
            AppLog.lifecycle.fault("프리플라이트 오류 [\(issue.code, privacy: .public)] \(issue.message, privacy: .public)")
        }
        assert(issues.isReleasable, "LeeoPreflight 오류가 있습니다 — 콘솔의 [LeeoPreflight] 를 보세요")
    }
    #endif

    var body: some Scene {
        WindowGroup {
            ContentView()
                // 개발자가 보낸 의견에 답장하면, 앱이 앞으로 올 때 답장을 시트로 보여 준다 (LeeoKit).
                .leeoFeedbackReplyNotice(BurningParchmentSpec.self)
                // 유료가 되면 축하, 모든 사용자가 한 번은 감사를 받는다 (LeeoKit).
                .leeoCelebrations(appName: BurningParchmentSpec.displayName)
                .debugLaunch()
                // 남은 인생 위젯에 나이와 요금제를 건넨다
                .lifeWidgetSync()
                .environmentObject(bedtimeManager)
                .environmentObject(deadlineManager)
                .environmentObject(reflectionManager)
                .environmentObject(excuseManager)
                .environmentObject(storeManager)
                .environmentObject(fragmentManager)
                .environmentObject(nightManager)
                .environmentObject(freeTimeManager)
                .environment(\.parchmentStyle,
                             ParchmentStyle.effective(raw: parchmentStyleRaw, isPro: storeManager.hasPlus))
                .environment(\.flameKind,
                             FlameKind.effective(raw: flameKindRaw, isPro: storeManager.hasPlus))
                .environment(\.flameSize, FlameSize(rawValue: flameSizeRaw) ?? .small)
                .preferredColorScheme(appTheme.colorScheme)
                // App Store 이벤트 링크(<번들 ID>://paywall)로 열리면 요금제를 띄운다 (LeeoKit).
                .leeoPaywallLink { PaywallView().environmentObject(storeManager) }
                // 아이폰 듀오: 시트 · 알림창이 접힌 선을 비킨다. 접혀 있으면 아무것도 바뀌지 않는다.
                .foldAware()
                // 만족도 질문은 앱을 켤 때가 아니라 해낸 직후에 묻는다 (ContentView)
        }
    }
}
