// ContentView.swift
// 메인 화면

import SwiftUI
import Combine
import WidgetKit
import TipKit
import LeeoKit

struct ContentView: View {
    @EnvironmentObject var bedtimeManager:    BedtimeManager
    @EnvironmentObject var deadlineManager:   DeadlineManager
    @EnvironmentObject var reflectionManager: ReflectionManager
    @EnvironmentObject var excuseManager:     BedtimeExcuseManager
    @EnvironmentObject var storeManager:      StoreManager
    @EnvironmentObject var fragmentManager:   FragmentManager
    @EnvironmentObject var nightManager:      NightManager
    @EnvironmentObject var freeTimeManager:   FreeTimeManager
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.layoutDirection) private var layoutDirection
    @State private var showSettings    = false
    @State private var showDeadlines   = false
    @State private var showReflections = false
    @State private var autoOpenReflectionInput = false
    @State private var showReflectionNudge = false
    /// 아침의 재 알림이 떠 있는지 — 떠 있는 동안 다른 안내는 접는다
    @State private var ashBannerShowing = false
    @AppStorage(FirstLoopGuide.dismissedKey) private var firstLoopDismissed = false
    @State private var nudgeEvaluatedThisSession = false
    @State private var showBlowOut     = false
    @State private var showFragments   = false
    /// 맨 끝 "남은 시간" 페이지에서 볼 것 — 자유시간 또는 주말 · 생일 같은 남은 날
    @AppStorage(RemainingKind.storageKey) private var remainingKind = RemainingKind.list
    /// 칩 줄이 놓인 자리 — 거기서 시작한 가로 쓸기는 페이지를 넘기지 않는다
    @State private var remainingPickerFrame: CGRect = .zero
    private static let mainSpace = "main"
    // 만족도 질문 — 회고·데드라인 화면에서 무언가를 해내고 돌아온 때 묻는다 (앱을 켜자마자가 아니라)
    @State private var showReviewGate  = false
    @State private var eventsAtVisit   = 0
    @State private var morningCheckIn: MorningCheckIn?
    @State private var keptLastNight = false
    @State private var evaluatingMorning = false
    /// 아침 확인을 저절로 띄운 밤(취침 시각). 하룻밤에 한 번만 띄우고, 그 뒤로는 사용자가 열 때만.
    @AppStorage("morningCheckInAutoShownBedtime") private var morningAutoShownBedtime: Double = 0
    @AppStorage("reflectionNudgeDismissedDate") private var nudgeDismissedISO: String = ""

    /// 밤에 앱이 켜져 있는 동안 "깨어 있던 흔적"을 남기는 간격
    private let awakeTicker = Timer.publish(every: 60, on: .main, in: .common).autoconnect()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    /// 아이폰 듀오를 펴면 재 항아리는 양피지 옆 판에 늘 서 있다. 밀어 넣지 않는다.
    @Environment(\.foldLayout) private var fold
    /// 옆 판의 재 항아리를 회고 입력을 연 채로 다시 세울 때 올린다.
    @State private var foldUrnRequest = 0

    /// 불꽃이 기기에 부담을 주면 가벼운 불꽃으로 바꾸자고 한 번 묻는다
    @StateObject private var flameLoad = FlameLoadMonitor()
    @AppStorage(LightFlame.storageKey) private var lightFlame = false
    @AppStorage(LightFlame.suggestedKey) private var lightFlameSuggested = false
    @State private var showLightFlameSuggestion = false

    /// 처음 연 사람에게 보이는 안내, 업데이트 뒤 한 번 보이는 새 소식
    @State private var showOnboarding = false
    @State private var showWhatsNew = false
    @State private var greeted = false
    @State private var onboardsUpdatedUser = false
    /// 앱을 처음 연 날 (AshMorningBanner 가 적는다)
    @AppStorage(AshMorning.firstSeenKey) private var firstSeenDay: Double = 0
    @AppStorage(LaunchAudience.onboardingKey) private var hasCompletedOnboarding = false
    @AppStorage(LaunchAudience.whatsNewKey) private var lastSeenWhatsNew = ""
    private let swipeTip = SwipePeriodsTip()
    /// 한 장씩 크게 보지 않고 모든 양피지를 한눈에 늘어놓는다
    @AppStorage(MainLayout.storageKey) private var showsOverview = false
    /// 새 짜임(설정 ▸ 앞으로 만들 기능 ▸ 새 디자인). 불 하나만 크게 두고, 머리 줄의 단추 다섯은 메뉴 하나로,
    /// 저절로 뜨던 안내와 권하는 띠는 띄우지 않는다. 기본은 켜짐이고(BurningParchmentApp), 끄면 예전 화면 그대로다.
    @AppStorage(LeeoPreview.key("design.new")) private var newDesign = false

    /// 머리 줄 아이콘의 불투명도. 대비 증가에서는 흐리게 두지 않는다.
    private var headerIconOpacity: Double { contrast == .increased ? 0.95 : 0.6 }

    private static let nudgeWindowSeconds: Double = 5400  // 취침 90분 전부터
    private static let nudgeAutoHideSeconds: Double = 9

    private var pages: [PeriodType] {
        let basePeriods: [PeriodType] = PeriodType.pageOrder
            .filter { !bedtimeManager.hiddenPeriods.contains($0.rawValue) }
        let nearestDeadline = deadlineManager.deadlines.first(where: { !$0.isExpired() })
        return basePeriods + (nearestDeadline != nil ? [.deadline] : [])
    }

    private var currentIndex: Int {
        pages.firstIndex(of: bedtimeManager.selectedPeriod) ?? 0
    }

    @ViewBuilder
    private var fullScreenGlow: some View {
        let progress: Double = {
            switch bedtimeManager.selectedPeriod {
            case .day:      return bedtimeManager.progress
            case .deadline: return deadlineManager.deadlines.first(where: { !$0.isExpired() })?.progress() ?? 0
            case .freeTime: return freeTimeManager.week().progress
            default:        return bedtimeManager.periodProgress
            }
        }()
        let k = 2.0 * (1.0 - progress)
        RadialGradient(
            colors: [
                Color.emberGlow.opacity(0.18 + progress * 0.07),
                Color.emberGlowDeep.opacity(0.07),
                Color.clear
            ],
            center: UnitPoint(
                x: min(1.0, max(0.3, 1.0 - k * 0.25)),
                y: min(0.5, max(0.1, 0.5 - k * 0.15))
            ),
            startRadius: 10,
            endRadius: 500
        )
        .burnPicture()
        .ignoresSafeArea()
    }

    var body: some View {
        // 아이폰 듀오를 펴면 왼쪽(세로면 아래)은 양피지, 오른쪽(위)은 재 항아리다.
        // 손은 양피지에서 기간을 넘기고 불을 끄고, 눈은 옆 판에서 지난 밤들이 남긴 재를 본다.
        // 접혀 있거나 보통 아이폰이면 양피지만 그린다. 지금 화면 그대로다.
        FoldSplitView {
            main
        } result: {
            NavigationStack {
                ReflectionUrnView(autoOpenInput: foldUrnRequest > 0)
                    .environmentObject(reflectionManager)
                    .environmentObject(storeManager)
            }
            .id(foldUrnRequest)
            .environment(\.foldLayout, .single)
        }
        // 접힌 채 재 항아리에 들어가 있다가 펴면, 같은 항아리가 옆 판에 서므로 왼쪽은 양피지로 돌아온다.
        .onChange(of: fold.isUnfolded) { _, unfolded in
            if unfolded, showReflections { showReflections = false }
            // 접으면 옆 판이 내려간다. 다시 펼 때 회고 입력이 저절로 또 열리지 않게 처음으로 돌린다.
            if !unfolded { foldUrnRequest = 0 }
        }
    }

    /// 재 항아리를 연다. 펼쳐 있으면 이미 옆 판에 있으니, 회고를 쓰러 갈 때만 그 판을 입력을 연 채로 다시 세운다.
    private func openReflections(withInput: Bool) {
        if fold.isUnfolded {
            if withInput { foldUrnRequest += 1 }
            return
        }
        autoOpenReflectionInput = withInput
        showReflections = true
    }

    /// 양피지가 다른 화면에 가려졌거나 앱이 앞에 있지 않을 때
    private var isParchmentCovered: Bool {
        showSettings || showDeadlines || showFragments || showBlowOut || showReflections
            || showOnboarding || showWhatsNew || morningCheckIn != nil || scenePhase != .active
    }

    private var main: some View {
        NavigationStack {
            ZStack {
                Color.appBackground.ignoresSafeArea()

                if !showsOverview, bedtimeManager.selectedPeriod != .day || bedtimeManager.isCountdownActive {
                    fullScreenGlow
                        .accessibilityHidden(true)
                }

                VStack(spacing: 0) {
                    if !newDesign { headerBar }
                    // 안내는 한 번에 하나만 — 아침의 재 > 저녁의 한 줄 > 오늘 밤 할 두 가지 > 옆으로 밀기
                    if !newDesign, !showsOverview, activeGuide == .swipe {
                        TipView(swipeTip, arrowEdge: .top)
                            .tipBackground(Color.appBackgroundWarm)
                            .padding(.horizontal, 20)
                    }
                    if !newDesign { tomorrowIntentStrip }
                    if activeGuide == .firstLoop { firstLoopGuide }
                    if showsOverview {
                        ParchmentOverview(periods: pages, title: title(for:)) { period in
                            withAnimation(.easeInOut(duration: 0.2)) {
                                bedtimeManager.selectedPeriod = period
                                showsOverview = false
                            }
                        }
                        .environmentObject(bedtimeManager)
                        .environmentObject(deadlineManager)
                        .frame(maxHeight: .infinity, alignment: .top)
                    } else if bedtimeManager.selectedPeriod == .freeTime {
                        RemainingKindPicker(selection: $remainingKind)
                            .padding(.bottom, 4)
                            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(Self.mainSpace)) } action: {
                                remainingPickerFrame = $0
                            }
                            .onDisappear { remainingPickerFrame = .zero }
                        // 남은 시간 페이지는 양피지 대신 세어 보기 — 자유시간도 그 한 종류다
                        RemainingPage(selection: $remainingKind)
                            .environment(\.parchmentAnimationPaused, isParchmentCovered)
                    } else if let board = nightBoard {
                        Button { showFragments = true } label: { board }
                            .buttonStyle(.plain)
                            .transition(.opacity)
                    } else {
                        BurningParchmentView()
                            .environment(\.parchmentAnimationPaused, isParchmentCovered)
                            .environmentObject(bedtimeManager)
                            .environmentObject(nightManager)
                    }
                    if newDesign { weekStrip; eveningActions } else { blowOutPrompt }
                    AshMorningBanner(covered: isParchmentCovered, showing: $ashBannerShowing, quiet: newDesign) { openReflections(withInput: false) }
                        .environmentObject(reflectionManager)
                    reflectionNudgeBanner
                    if showsOverview { Spacer().frame(height: 16) } else { pageIndicator }
                }
                // iPad 에서는 양피지가 화면 폭만큼 납작하게 늘어나지 않도록 아이폰과 비슷한 폭의 기둥으로 세운다
                .frame(maxWidth: 600)
            }
            // 남은 시간 페이지는 목록 · 세어 보기가 세로로 스크롤되므로 스크롤과 함께 받는다.
            // 다만 칩 줄에서 시작한 쓸기는 칩을 넘기는 것이니 페이지를 넘기지 않는다.
            .coordinateSpace(name: Self.mainSpace)
            .simultaneousGesture(
                DragGesture(minimumDistance: 30, coordinateSpace: .named(Self.mainSpace))
                    .onEnded { value in
                        guard !showsOverview, !remainingPickerFrame.contains(value.startLocation) else { return }
                        // 쓸기는 화면 그대로의 방향으로 온다. 오른쪽에서 왼쪽으로 읽는 언어는 다음 쪽이 왼쪽에 있으므로 뒤집는다.
                        let dx = layoutDirection == .rightToLeft ? -value.translation.width : value.translation.width
                        let dy = value.translation.height
                        guard abs(dx) > abs(dy) * 1.5 else { return }
                        swipeTip.invalidate(reason: .actionPerformed)
                        let idx = currentIndex
                        if dx < 0, idx < pages.count - 1 {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                bedtimeManager.selectedPeriod = pages[idx + 1]
                            }
                        } else if dx > 0, idx > 0 {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                bedtimeManager.selectedPeriod = pages[idx - 1]
                            }
                        }
                    }
            )
            .toolbar(newDesign ? .visible : .hidden, for: .navigationBar)
            .toolbarBackground(.hidden, for: .navigationBar)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if newDesign {
                    ToolbarItem(placement: .principal) {
                        headerTitle(font: .system(.headline, design: .serif), color: .ink)
                            .accessibilityIdentifier("nav.title")
                    }
                    // 재 항아리는 매일 저녁 쌓이는 것을 보는 자리라 메뉴에 넣지 않는다. 듀오를 펴면 이미 옆 판에 서 있다.
                    if !fold.isUnfolded {
                        ToolbarItem(placement: .topBarTrailing) {
                            AshUrnButton { openReflections(withInput: false) }
                                .environmentObject(reflectionManager)
                        }
                    }
                    ToolbarItem(placement: .topBarTrailing) { moreMenu }
                }
            }
            .navigationDestination(isPresented: $showReflections) {
                ReflectionUrnView(autoOpenInput: autoOpenReflectionInput)
                    .environmentObject(reflectionManager)
                    .environmentObject(storeManager)
            }
        }
        .sheet(isPresented: $showSettings) {
            SettingsView()
                .environmentObject(bedtimeManager)
                .environmentObject(storeManager)
        }
        .sheet(isPresented: $showDeadlines) {
            DeadlineListView()
                .environmentObject(deadlineManager)
                .environmentObject(storeManager)
        }
        .fullScreenCover(isPresented: $showBlowOut) {
            BlowOutView()
                .environmentObject(bedtimeManager)
                .environmentObject(fragmentManager)
                .environmentObject(nightManager)
                .foldConfined()
        }
        .sheet(isPresented: $showFragments) {
            FragmentCollectionView()
                .environmentObject(fragmentManager)
                .environmentObject(reflectionManager)
                .environmentObject(bedtimeManager)
                .environmentObject(nightManager)
                .environmentObject(excuseManager)
                .environmentObject(storeManager)
        }
        .sheet(item: $morningCheckIn, onDismiss: {
            // 제시간에 잠든 밤의 조각이 붙는 것까지 보여 준다
            if keptLastNight { showFragments = true }
            keptLastNight = false
        }) { checkIn in
            MorningCheckInView(checkIn: checkIn) { keptLastNight = true }
                .environmentObject(bedtimeManager)
                .environmentObject(nightManager)
                .environmentObject(fragmentManager)
                .environmentObject(excuseManager)
        }
        // Siri · Spotlight 에서 데드라인을 누르면 목록을 연다(목록이 그 데드라인을 띄운다)
        .onChange(of: DeadlineRouter.shared.deadlineID, initial: true) { _, id in
            if id != nil { showDeadlines = true }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active || phase == .background {
                Task { await DeadlineEntity.reindex() }
            }
            if phase == .active {
                // App Store 에서 코드를 쓰거나 다른 기기에서 산 뒤 돌아왔을 수 있다 — 권한을 다시 읽는다
                Task { await storeManager.refresh() }
                // 위젯 · 알림에서 불을 껐을 수 있다
                fragmentManager.reload()
                nightManager.reload()
                bedtimeManager.recalculate()
                WidgetCenter.shared.reloadAllTimelines()
                if bedtimeManager.selectedPeriod == .deadline &&
                   deadlineManager.deadlines.filter({ !$0.isExpired() }).isEmpty {
                    bedtimeManager.selectedPeriod = .day
                }
                nudgeEvaluatedThisSession = false
                greetByAudience()
                noteAwakeIfNight()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                    evaluateReflectionNudge()
                    evaluateMorning()
                }
            }
        }
        .onChange(of: bedtimeManager.isCountdownActive) { _, active in
            if active {
                evaluateReflectionNudge()
                evaluateMorning()
            }
        }
        .onChange(of: bedtimeManager.currentNight) { _, night in
            // 새 밤이 시작되면 확인받지 못한 지난 밤들은 그을음 없이 닫는다
            if NightManager.isEnabled, let night { nightManager.closeUnanswered(before: night.start) }
            noteAwakeIfNight()
        }
        .onReceive(NotificationCenter.default.publisher(for: TonightFire.didPutOut)) { _ in
            fragmentManager.reload()
            nightManager.reload()
        }
        .onReceive(awakeTicker) { _ in
            if scenePhase == .active { noteAwakeIfNight() }
        }
        .onChange(of: showReflections) { _, isShowing in
            if !isShowing { autoOpenReflectionInput = false }
            askForReviewIfAccomplished(returning: !isShowing)
        }
        .onChange(of: showDeadlines) { _, isShowing in
            askForReviewIfAccomplished(returning: !isShowing)
        }
        .leeoReviewGate(BurningParchmentSpec.self, isPresented: $showReviewGate)
        // 양피지가 보이며 타는 동안에만 잰다. 이미 가볍거나 한 번 물었으면 재지 않는다.
        .onChange(of: !lightFlame && !lightFlameSuggested && !reduceMotion && !isParchmentCovered, initial: true) { _, watch in
            if watch { flameLoad.start() } else { flameLoad.stop() }
        }
        .onChange(of: flameLoad.isHeavy) { _, heavy in
            guard heavy, !lightFlame, !lightFlameSuggested, !isParchmentCovered, !showReviewGate else { return }
            lightFlameSuggested = true
            showLightFlameSuggestion = true
        }
        .alert("불꽃이 기기에 부담을 주고 있어요", isPresented: $showLightFlameSuggestion) {
            Button("가볍게 바꾸기") { lightFlame = true }
            Button("나중에", role: .cancel) {}
        } message: {
            Text("가벼운 불꽃은 불꽃을 덜 자주 그려서 배터리와 발열을 줄여요. 설정 ▸ 불꽃 크기에서 언제든 바꿀 수 있어요")
        }
        .fullScreenCover(isPresented: $showOnboarding) {
            BurningOnboardingView { skipped in
                // 처음 안내를 마친 자리 — 설정에서 다시 본 것은 세지 않는다
                // 업데이트로 본 사람은 이름을 나눠, 처음 온 사람의 비율이 흐려지지 않게 한다
                let name = (onboardsUpdatedUser ? "onboarding_update_" : "onboarding_") + (skipped ? "skipped" : "completed")
                LeeoAnalyticsCenter.track(.custom(name: name, parameters: [:]))
                hasCompletedOnboarding = true
                showOnboarding = false
                bedtimeManager.requestNotificationPermission()
            }
            .environmentObject(bedtimeManager)
            .foldConfined()
        }
        .sheet(isPresented: $showWhatsNew) {
            WhatsNewView { showWhatsNew = false }
                .presentationDragIndicator(.visible)
        }
        .onAppear {
            AppLaunch.firstScreenAppeared()
            greetByAudience()
            noteAwakeIfNight()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                evaluateReflectionNudge()
                evaluateMorning()
            }
        }
    }

    // MARK: - 만족도 질문

    /// 회고·데드라인 화면을 열 때 해낸 일 수를 적어 두고, 닫고 돌아왔을 때 늘었으면 묻는다.
    /// 불 끄기는 "잘 자요"로 끝나는 잠자리 의식이라 거기서는 묻지 않는다.
    private func askForReviewIfAccomplished(returning: Bool) {
        let events = LeeoEngagement.shared.significantEventCount
        guard returning else { eventsAtVisit = events; return }
        guard events > eventsAtVisit, LeeoReviewRequest.shouldRequest() else { return }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.8))   // 화면이 돌아오는 전환이 끝난 뒤
            let busy = showSettings || showDeadlines || showReflections || showReflectionNudge || showBlowOut
                || showFragments || morningCheckIn != nil || showOnboarding || showWhatsNew || showReviewGate
            guard !busy, LeeoReviewRequest.shouldRequest() else { return }
            LeeoReviewRequest.markRequested()
            showReviewGate = true
        }
    }

    // MARK: - 처음 온 사람 · 업데이트한 사람

    private func greetByAudience() {
        // 전체 화면 안내가 닫히면 onAppear 가 다시 불린다 — 한 번만 판단한다
        guard !greeted else { return }
        greeted = true
        #if DEBUG
        // UI 시험·스크린샷: 실행 횟수와 상관없이 안내를 띄운다 (-showOnboarding YES)
        if UserDefaults.standard.bool(forKey: "showOnboarding") {
            showOnboarding = true
            return
        }
        // 스크린샷·UI 시험: 첫 실행이어도 안내·새 소식을 띄우지 않는다 (-skipOnboarding YES)
        if UserDefaults.standard.bool(forKey: "skipOnboarding") { return }
        #endif
        let audience = LaunchAudience.resolve(launchCount: LeeoEngagement.shared.launchCount,
                                              hasCompletedOnboarding: hasCompletedOnboarding,
                                              lastSeenWhatsNew: lastSeenWhatsNew)
        switch audience {
        case .returningNeedsOnboarding where showSettings || showDeadlines || showFragments || showBlowOut
            || showReflections || morningCheckIn != nil:
            // 다른 화면이 이미 떠 있으면 겹쳐 띄울 수 없다. 다음에 열 때 보여 준다.
            // 밤이라고 미루지는 않는다 — 잘 때만 여는 사람은 영영 못 본다 (건너뛰기 한 번이면 불을 끌 수 있다)
            greeted = false
        case .newcomer, .returningNeedsOnboarding:
            // 안내와 "새로워졌어요"를 잇달아 띄우지 않는다 — 새 소식은 본 것으로 적는다
            lastSeenWhatsNew = WhatsNewContent.version
            onboardsUpdatedUser = audience == .returningNeedsOnboarding
            showOnboarding = true
        case .returningNeedsWhatsNew:
            lastSeenWhatsNew = WhatsNewContent.version
            showWhatsNew = true
        case .returning:
            break
        }
    }

    // MARK: - 처음 쓰는 사람의 오늘 밤 할 두 가지

    /// 메인 화면에 지금 서 있는 안내. 겹치지 않게 하나만 고른다.
    private enum Guide { case ashMorning, reflectionNudge, firstLoop, swipe }

    private var activeGuide: Guide {
        if ashBannerShowing { return .ashMorning }
        if showReflectionNudge { return .reflectionNudge }
        if wantsFirstLoopGuide { return .firstLoop }
        return .swipe
    }

    private var wantsFirstLoopGuide: Bool {
        !newDesign
            && !firstLoopDismissed
            && bedtimeManager.selectedPeriod == .day
            && bedtimeManager.isCountdownActive
            && FirstLoopGuide.isNeeded(everWrote: !reflectionManager.reflections.isEmpty,
                                       everBlew: !fragmentManager.fragments.isEmpty)
    }

    @ViewBuilder
    private var firstLoopGuide: some View {
        if wantsFirstLoopGuide {
            FirstLoopGuide(
                wroteToday: reflectionManager.hasReflectionToday,
                blewTonight: tonightFragment != nil,
                canBlow: bedtimeManager.isInBlowOutWindow,
                blowFrom: bedtimeManager.currentBedDate.addingTimeInterval(-BedtimeManager.blowOutWindowSeconds),
                onWrite: { openReflections(withInput: true) },
                onBlow: { showBlowOut = true })
            .padding(.horizontal, 24)
            .padding(.top, 4)
        }
    }

    // MARK: - Tomorrow Intent Strip
    // 어제 missed로 분류한 회고들의 "내일 어떻게?" 한 줄을 양피지 위에 띠로 띄움.
    // day 페이지에서만 노출하고, 양피지가 타들어갈수록 함께 페이드아웃.

    @ViewBuilder
    private var tomorrowIntentStrip: some View {
        let intents = reflectionManager.yesterdayPendingIntents
        if bedtimeManager.selectedPeriod == .day,
           !bedtimeManager.isBeforeWakeTime,
           bedtimeManager.isCountdownActive,
           !intents.isEmpty {
            let fade = max(0.0, 1.0 - bedtimeManager.progress * 1.3)
            intentStripCard(intents)
                .padding(.horizontal, 28)
                .padding(.top, 4)
                .opacity(fade)
                .accessibilityElement(children: .combine)
                .accessibilityLabel("어제 못한 것 \(intents.count)개")
                .accessibilityValue(intents.prefix(3).map { $0.intent }.joined(separator: ", "))
        }
    }

    /// 양피지 빛깔의 띠. 식을 나눠 두어 타입 검사가 가볍다.
    private static let intentInk = Color(red: 0.45, green: 0.32, blue: 0.18)
    private static let intentPaper = LinearGradient(
        colors: [Color(red: 0.86, green: 0.78, blue: 0.62).opacity(0.85),
                 Color(red: 0.78, green: 0.68, blue: 0.50).opacity(0.78)],
        startPoint: .topLeading, endPoint: .bottomTrailing)

    private func intentStripCard(_ intents: [(text: String, intent: String)]) -> some View {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 5) {
                    Image(systemName: "scroll")
                        .scaledFont(size: 10)
                        .foregroundColor(.ember.opacity(0.75))
                    Text("어제 못한 것")
                        .font(.system(.caption2, design: .serif).weight(.medium))
                        .foregroundColor(.ember.opacity(0.75))
                }
                ForEach(Array(intents.prefix(3).enumerated()), id: \.offset) { _, item in
                    HStack(alignment: .top, spacing: 6) {
                        Text("·")
                            .font(.caption.weight(.bold))
                            .foregroundColor(.ember.opacity(0.6))
                        Text(item.intent)
                            .font(.system(.caption, design: .serif))
                            .foregroundColor(Self.intentInk)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                }
                if intents.count > 3 {
                    Text("외 \(intents.count - 3)개")
                        .font(.system(.caption2, design: .serif))
                        .foregroundColor(.ember.opacity(0.5))
                }
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(Self.intentPaper)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(Color.brown.opacity(0.25), lineWidth: 1)
                    )
                    .shadow(color: .black.opacity(0.25), radius: 4, y: 2)
            )
    }

    // MARK: - Blow Out (취침 30분 전 불 끄기)

    private var tonightFragment: ParchmentFragment? {
        fragmentManager.fragment(forBedtime: bedtimeManager.currentBedDate)
    }

    /// 취침 이후, 아직 끄지 않은 내일의 양피지가 타고 있는가
    private var isTomorrowBurning: Bool {
        guard NightManager.isEnabled, let night = bedtimeManager.currentNight else { return false }
        // 기상 30분 전부터는 "곧 기상" 화면이라 끌 것이 보이지 않는다
        if bedtimeManager.isBeforeWakeTime && bedtimeManager.remainingSeconds <= 1800 { return false }
        if fragmentManager.fragment(forBedtime: night.start) != nil { return false }
        let record = nightManager.record(forBedtime: night.start) ?? NightRecord(bedtimeDate: night.start, wakeDate: night.end)
        return record.extinguishedAt == nil && !record.wentOutAlone(now: Date())
    }

    @ViewBuilder
    private var blowOutPrompt: some View {
        if bedtimeManager.selectedPeriod == .day {
            if isTomorrowBurning {
                blowOutButton
                    .accessibilityHint("내일의 양피지에 붙은 불을 끕니다")
            } else if let last = askableNight {
                // 아침 확인을 닫아 두었다면 여기서 다시 열 수 있다. 답하지 않으면 그을음 없이 넘어간다.
                Button {
                    morningCheckIn = MorningCheckIn(night: last)
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "sunrise")
                        Text("어젯밤은 어땠나요?")
                            .font(.system(.body, design: .serif).weight(.medium))
                        Image(systemName: "chevron.forward")
                            .font(.body)
                    }
                    .foregroundColor(.inkMuted.opacity(0.85))
                    .padding(.vertical, 8)
                    .padding(.horizontal, 14)
                }
                .padding(.bottom, 6)
                .transition(.opacity)
            } else if bedtimeManager.isCountdownActive, tonightFragment != nil {
                Button { showFragments = true } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "smoke.fill")
                            .scaledFont(size: 12)
                        Text("불을 껐어요 · 이어 붙인 밤 보기")
                            .font(.system(.footnote, design: .serif).weight(.medium))
                        Image(systemName: "chevron.forward")
                            .scaledFont(size: 10, weight: .semibold)
                    }
                    .foregroundColor(.inkMuted.opacity(0.75))
                    .padding(.vertical, 8)
                    .padding(.horizontal, 14)
                }
                .padding(.bottom, 6)
                .transition(.opacity)
            } else if bedtimeManager.isInBlowOutWindow, activeGuide != .firstLoop {
                // '오늘 밤 할 두 가지' 가 떠 있으면 그 안의 '후 불어 불 끄기' 가 같은 입구다.
                blowOutButton
                    .accessibilityHint("오늘 하루의 불을 끄고 남은 조각을 모아둡니다")
            }
        }
    }

    // MARK: - 새 짜임: 단추 하나, 메뉴 하나

    /// 아직 답하지 않은 어젯밤. 불을 끈 밤과 앱을 쓰기 전의 밤은 묻지 않는다.
    private var askableNight: DateInterval? {
        guard NightManager.isEnabled, bedtimeManager.isCountdownActive, let last = bedtimeManager.lastNight,
              nightManager.isPending(last), fragmentManager.fragment(forBedtime: last.start) == nil,
              firstSeenDay > 0,
              ParchmentFragment.nightDate(ofBedtime: last.start).timeIntervalSince1970 >= firstSeenDay else { return nil }
        return last
    }

    /// 불을 끈 밤에는 아침까지 이어 붙인 밤이 첫 화면이다 — 끄고 싶어지는 것은 채워진 자리다
    private var nightBoard: NightBoardView? {
        guard newDesign, bedtimeManager.selectedPeriod == .day else { return nil }
        let bed = bedtimeManager.currentNight?.start ?? bedtimeManager.currentBedDate
        guard let piece = fragmentManager.fragment(forBedtime: bed) else { return nil }
        let nights = nightManager.answered
        guard let week = NightWeek(fragments: fragmentManager.fragments, nights: nights, tonight: piece.nightDate) else { return nil }
        let countdown = bedtimeManager.currentNight.map {
            String(localized: "기상까지 \(BurningParchmentView.durationString(max($0.end.timeIntervalSince(Date()), 60)))")
        } ?? String(localized: "취침까지 \(bedtimeManager.remainingKoreanString)")
        return NightBoardView(
            sheet: NightSheet(month: piece.nightDate, fragments: fragmentManager.fragments, nights: nights,
                              tonight: piece.nightDate, mirrored: layoutDirection == .rightToLeft),
            week: week, comfort: Comfort.line(for: piece.nightDate), newest: fragmentManager.fragments.first, isCovered: isParchmentCovered, countdown: countdown)
    }

    /// 요즘 잘 하고 있는지 — 최근 이레의 조각. 저녁에는 비어 있는 오늘 밤 자리를 말한다.
    @ViewBuilder
    private var weekStrip: some View {
        if bedtimeManager.selectedPeriod == .day, !showsOverview, activeGuide != .firstLoop, bedtimeManager.isCountdownActive,
           tonightFragment == nil,
           let week = NightWeek(fragments: fragmentManager.fragments, nights: nightManager.answered,
                                tonight: ParchmentFragment.nightDate(ofBedtime: bedtimeManager.currentBedDate)) {
            Button { showFragments = true } label: {
                NightWeekStrip(week: week, isEvening: bedtimeManager.remainingSeconds <= Self.nudgeWindowSeconds)
            }
                .buttonStyle(.plain)
                .padding(.bottom, 12)
        }
    }

    /// 새 짜임에서 화면에 서는 단추는 저녁의 둘뿐이다 — 한 줄 남기기(취침 90분 전부터, 쓰면 사라진다)와
    /// 불 끄기(취침 30분 전부터, 또는 밤사이 내일의 양피지가 탈 때). 낮에는 아무것도 서지 않는다.
    /// "어젯밤은 어땠나요?" 는 메뉴로 옮겼고, "불을 껐어요" 줄은 꺼진 양피지가 이미 말하므로 두지 않는다.
    @ViewBuilder
    private var eveningActions: some View {
        if bedtimeManager.selectedPeriod == .day, !showsOverview {
            VStack(spacing: 10) {
                if bedtimeManager.isCountdownActive, bedtimeManager.remainingSeconds <= Self.nudgeWindowSeconds,
                   tonightFragment == nil, let promise = excuseManager.promise(forBedtime: bedtimeManager.currentBedDate) {
                    VStack(spacing: 2) {
                        Text("오늘의 약속").foregroundStyle(Color.inkMuted)
                        Text(promise).fontWeight(.medium).foregroundStyle(Color.ink)
                    }
                    .font(.system(.body, design: .serif))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
                    .accessibilityElement(children: .combine)
                }
                if isReflectionTime {
                    Button { openReflections(withInput: true) } label: {
                        Label("오늘을 한 줄 남기기", systemImage: "square.and.pencil")
                    }
                    .buttonStyle(.bordered)
                }
                if isTomorrowBurning
                    || (bedtimeManager.isInBlowOutWindow && !(bedtimeManager.isCountdownActive && tonightFragment != nil)) {
                    Button { showBlowOut = true } label: {
                        Label("후 불어서 불 끄기", systemImage: "wind")
                            .foregroundStyle(Color.onEmber)
                    }
                    .buttonStyle(.borderedProminent)
                    .accessibilityHint(isTomorrowBurning ? Text("내일의 양피지에 붙은 불을 끕니다")
                                                         : Text("오늘 하루의 불을 끄고 남은 조각을 모아둡니다"))
                }
            }
            .controlSize(.large)
            .tint(.ember)
            .padding(.bottom, 8)
        }
    }

    /// 머리 줄에 늘어서 있던 단추 가운데 재 항아리만 밖에 두고 나머지(이어 붙인 밤 · 한눈에 보기 · 데드라인 · 설정)를 담는다.
    private var moreMenu: some View {
        Menu {
            if !fragmentManager.fragments.isEmpty || !nightManager.answered.isEmpty {
                Button { showFragments = true } label: {
                    Label("이어 붙인 밤", systemImage: "square.grid.3x3.fill")
                }
            }
            Button { showDeadlines = true } label: {
                Label("데드라인", systemImage: "flag")
            }
            if let last = askableNight {
                Button {
                    morningCheckIn = MorningCheckIn(night: last)
                } label: {
                    Label("어젯밤은 어땠나요?", systemImage: "sunrise")
                }
            }
            Divider()
            Button {
                withAnimation(.easeInOut(duration: 0.2)) { showsOverview.toggle() }
            } label: {
                if showsOverview {
                    Label("크게 보기", systemImage: "rectangle.portrait")
                } else {
                    Label("한눈에 보기", systemImage: "list.bullet")
                }
            }
            Button { showSettings = true } label: {
                Label("설정", systemImage: "gearshape")
            }
        } label: {
            Label("더 보기", systemImage: "ellipsis")
        }
        .tint(.ink)
    }

    private var blowOutButton: some View {
        Button { showBlowOut = true } label: {
            HStack(spacing: 10) {
                Image(systemName: "wind")
                    .scaledFont(size: 14, weight: .semibold)
                Text("후 불어서 불 끄기")
                    .font(.system(.subheadline, design: .serif).weight(.semibold))
            }
            .foregroundColor(.onEmber)
            .padding(.vertical, 12)
            .padding(.horizontal, 22)
            .background(Capsule().fill(Color.ember))
            .shadow(color: .ember.opacity(0.35), radius: 10, y: 3)
        }
        .padding(.bottom, 8)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    // MARK: - Reflection Nudge

    @ViewBuilder
    private var reflectionNudgeBanner: some View {
        if showReflectionNudge {
            Button {
                openReflections(withInput: true)
                markNudgeDismissedToday()
                withAnimation(.easeIn(duration: 0.3)) { showReflectionNudge = false }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "moon.stars.fill")
                        .scaledFont(size: 13)
                        .foregroundColor(.ember.opacity(0.85))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("오늘 한 줄, 남기고 잘까요?")
                            .font(.system(.footnote, design: .serif).weight(.medium))
                            .foregroundColor(.ember.opacity(0.92))
                        Text("재 항아리에 담아주세요")
                            .font(.caption2)
                            .foregroundColor(.inkMuted.opacity(0.6))
                    }
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.forward")
                        .scaledFont(size: 11, weight: .semibold)
                        .foregroundColor(.ember.opacity(0.55))
                }
                .padding(.vertical, 10)
                .padding(.horizontal, 14)
                .background(
                    nudgeBackground
                        .overlay(Capsule().stroke(Color.ember.opacity(contrast == .increased ? 0.8 : 0.35), lineWidth: 1))
                )
                .shadow(color: .ember.opacity(0.2), radius: 10, y: 2)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 6)
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .accessibilityLabel("오늘의 회고를 남길까요? 탭하면 작성 화면으로 이동합니다")
            .accessibilityInputLabels([Text("회고")])
        }
    }

    /// 투명도 줄이기를 켜면 비치는 유리 대신 불투명한 바탕을 쓴다
    @ViewBuilder
    private var nudgeBackground: some View {
        if reduceTransparency {
            Capsule().fill(Color.appBackgroundWarm)
        } else {
            Capsule().fill(.ultraThinMaterial)
        }
    }

    /// 잠들기 90분 전부터, 오늘 한 줄을 아직 안 남겼을 때
    private var isReflectionTime: Bool {
        !reflectionManager.hasReflectionToday
        && bedtimeManager.isCountdownActive
        && bedtimeManager.remainingSeconds > 0
        && bedtimeManager.remainingSeconds < Self.nudgeWindowSeconds
    }

    private func evaluateReflectionNudge() {
        // 새 짜임은 떴다 사라지는 띠 대신 저녁에 '한 줄 남기기' 단추를 세운다(eveningActions).
        guard !newDesign,
              !nudgeEvaluatedThisSession,
              !showReflectionNudge,
              !ashBannerShowing,
              !isNudgeDismissedToday,
              isReflectionTime else { return }
        nudgeEvaluatedThisSession = true
        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.55, dampingFraction: 0.85)) {
            showReflectionNudge = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.nudgeAutoHideSeconds) {
            withAnimation(.easeIn(duration: 0.4)) {
                showReflectionNudge = false
            }
        }
    }

    // MARK: - Night & Morning
    // 밤사이 내일의 양피지가 타는 건 보여주기만 하고, 그을음은 아침에 확인된 만큼만 남긴다.

    private func noteAwakeIfNight() {
        guard NightManager.isEnabled, let night = bedtimeManager.currentNight else { return }
        nightManager.noteAwake(in: night)
    }

    /// 낮에 앱을 열면 어젯밤을 확정한다. 건강 앱 기록이 있으면 묻지 않고, 없으면 하룻밤에 한 번만 묻는다.
    private func evaluateMorning() {
        guard morningCheckIn == nil, !evaluatingMorning, !showBlowOut, !showOnboarding, !showWhatsNew,
              bedtimeManager.isCountdownActive, let night = bedtimeManager.lastNight else { return }

        // 옮겨붙는 흐름이 꺼져 있으면 아침에는 아무것도 띄우지 않는다 — 잠든 시각도, 조각 뒷면 쓰기도.
        // 앱은 자기 전에 후 불어 끄는 의식까지만 맡고, 그날의 한 줄은 회고에서 쓴다.
        guard NightManager.isEnabled else { return }
        // 더 지난 밤은 이제 묻지 않는다 — 앱을 며칠 안 열었어도 그 밤들은 그을음 없이 지나간다
        nightManager.closeUnanswered(before: night.start)

        // 취침 전에 스스로 불을 껐다 — 확인할 것이 없다
        if nightManager.isPending(night), let fragment = fragmentManager.fragment(forBedtime: night.start),
           !fragment.isFellAsleep {
            nightManager.resolve(night, outcome: .keptBedtime)
            return
        }
        guard askableNight == night else { return }

        let key = night.start.timeIntervalSince1970
        guard morningAutoShownBedtime != key else { return }
        evaluatingMorning = true
        // 건강 앱 조회는 원격으로 끌 수 있고, 세이프 모드에서는 건너뛴다 — 그때는 아침에 직접 묻는다
        let readsHealth = BurningFlag.sleepHealth.isEnabled && !AppLaunch.isSafeMode
        Task { @MainActor in
            defer { evaluatingMorning = false }
            let onset = readsHealth ? await SleepHealth.sleepOnset(in: night) : nil
            guard onset != nil || !nightManager.isTiredOfAsking else { return }
            morningAutoShownBedtime = key
            nightManager.markAsked(night)
            LeeoAnalyticsCenter.track(.custom(name: "morning_asked", parameters: [:]))
            morningCheckIn = MorningCheckIn(night: night, sleptAt: onset)
        }
    }

    private var isNudgeDismissedToday: Bool {
        nudgeDismissedISO == Self.todayKey()
    }

    private func markNudgeDismissedToday() {
        nudgeDismissedISO = Self.todayKey()
    }

    /// 화면을 그릴 때마다 불리므로 포매터는 한 번만 만든다.
    private static let dayKeyFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.calendar = Calendar(identifier: .gregorian)
        return f
    }()

    private static func todayKey() -> String {
        dayKeyFormatter.string(from: Date())
    }

    // MARK: - Page Indicator

    @ViewBuilder
    private var pageIndicator: some View {
        if bedtimeManager.indicatorVisible {
            HStack(spacing: indicatorSpacing) {
                ForEach(Array(pages.enumerated()), id: \.offset) { idx, period in
                    if period == .freeTime {
                        freeTimeIndicatorItem(isActive: idx == currentIndex)
                    } else {
                        indicatorItem(isActive: idx == currentIndex)
                    }
                }
            }
            .padding(.bottom, 16)
            .accessibilityHidden(true)
        } else {
            Spacer().frame(height: 24)
        }
    }

    private var indicatorSpacing: CGFloat {
        switch bedtimeManager.indicatorShape {
        case .dot, .pill: return 6
        case .line, .bar: return 4
        }
    }

    /// 불타는 자유시간 페이지는 다른 기간과 성격이 달라(하루·주·달처럼 이어서 타지 않고
    /// 정해 둔 시간에만 탄다) 점 대신 모래시계로 구분한다. 고른 인디케이터 모양과 상관없이 같다.
    /// 지금 타는 중이면 비활성일 때도 은은하게 불빛을 띤다.
    private func freeTimeIndicatorItem(isActive: Bool) -> some View {
        let burning = freeTimeManager.week().isBurning
        return Image(systemName: isActive || burning ? "hourglass" : "hourglass.bottomhalf.filled")
            .font(.system(size: isActive ? 12 : 9, weight: .semibold))
            .foregroundColor(isActive ? .ember : (burning ? .ember.opacity(0.55) : .inkMuted.opacity(0.35)))
            .frame(height: 12)
            .animation(.easeInOut(duration: 0.2), value: isActive)
    }

    @ViewBuilder
    private func indicatorItem(isActive: Bool) -> some View {
        if !bedtimeManager.indicatorSymbol.isEmpty {
            Image(systemName: bedtimeManager.indicatorSymbol)
                .font(.system(size: isActive ? 11 : 8))
                .foregroundColor(isActive ? .ember : .inkMuted.opacity(0.3))
                .animation(.easeInOut(duration: 0.2), value: isActive)
        } else {
            switch bedtimeManager.indicatorShape {
            case .dot:
                Circle()
                    .fill(isActive ? Color.ember : Color.inkMuted.opacity(0.3))
                    .frame(width: isActive ? 8 : 6, height: isActive ? 8 : 6)
                    .animation(.easeInOut(duration: 0.2), value: isActive)
            case .pill:
                Capsule()
                    .fill(isActive ? Color.ember : Color.inkMuted.opacity(0.3))
                    .frame(width: isActive ? 22 : 8, height: 8)
                    .animation(.easeInOut(duration: 0.2), value: isActive)
            case .line:
                RoundedRectangle(cornerRadius: 2)
                    .fill(isActive ? Color.ember : Color.inkMuted.opacity(0.25))
                    .frame(width: isActive ? 20 : 6, height: 3)
                    .animation(.easeInOut(duration: 0.2), value: isActive)
            case .bar:
                RoundedRectangle(cornerRadius: 3)
                    .fill(isActive ? Color.ember : Color.inkMuted.opacity(0.25))
                    .frame(width: 14, height: 6)
                    .animation(.easeInOut(duration: 0.2), value: isActive)
            }
        }
    }

    // MARK: - Header
    private var headerBar: some View {
        // 제목이 단추에 밀려 세로로 꺾이지 않게, 한 줄에 다 안 들어가면 단추를 위 · 제목을 아래로 둔다
        // (화면 확대, 듀오의 한쪽, 큰 글씨, 제목이 긴 언어).
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top) {
                headerTitle()
                Spacer()
                headerIcons.padding(.top, 10)
            }
            VStack(alignment: .leading, spacing: 8) {
                HStack { Spacer(); headerIcons }
                headerTitle()
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 8)
        .padding(.bottom, 4)
    }

    /// 지금 보는 기간의 이름. 지금 화면은 큰 제목(34pt), 새 짜임은 내비게이션 막대 가운데의 작은 제목이다.
    private func headerTitle(font: Font = .system(.largeTitle, design: .serif).weight(.bold),
                             color: Color = .ember.opacity(0.9)) -> some View {
        Text(showsOverview ? String(localized: "한눈에") : title(for: bedtimeManager.selectedPeriod))
            .font(font)
            .foregroundColor(color)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: bedtimeManager.selectedPeriod)
            .accessibilityAddTraits(.isHeader)
            .accessibilityValue(showsOverview ? Text(verbatim: "") : Text("페이지 \(currentIndex + 1) / \(pages.count)"))
            .accessibilityHint("위아래로 스와이프해 페이지 이동")
            .accessibilityAdjustableAction { direction in
                let idx = currentIndex
                switch direction {
                case .increment:
                    if idx < pages.count - 1 {
                        bedtimeManager.selectedPeriod = pages[idx + 1]
                    }
                case .decrement:
                    if idx > 0 {
                        bedtimeManager.selectedPeriod = pages[idx - 1]
                    }
                @unknown default: break
                }
            }
    }

    private var headerIcons: some View {
        HStack(spacing: 0) {
            if !fragmentManager.fragments.isEmpty {
                Button(action: { showFragments = true }) {
                    Image(systemName: "square.grid.3x3.fill")
                        .scaledFont(size: 17)
                        .foregroundColor(.ember.opacity(headerIconOpacity))
                    .headerHitArea()
                }
                .accessibilityLabel("이어 붙인 밤")
                .accessibilityValue("\(fragmentManager.fragments.count)개")
                .accessibilityInputLabels([Text("이어 붙인 밤"), Text("조각")])
            }

            Button {
                withAnimation(.easeInOut(duration: 0.2)) { showsOverview.toggle() }
            } label: {
                Image(systemName: showsOverview ? "rectangle.portrait" : "list.bullet")
                    .scaledFont(size: 18)
                    .foregroundColor(.ember.opacity(headerIconOpacity))
                    .headerHitArea()
            }
            .accessibilityLabel(showsOverview ? Text("크게 보기") : Text("한눈에 보기"))
            .accessibilityHint("모든 양피지를 한 화면에 늘어놓거나 한 장씩 크게 봅니다")
            .accessibilityInputLabels([Text("한눈에 보기"), Text("목록"), Text("크게 보기")])

            AshUrnButton { openReflections(withInput: false) }
                .environmentObject(reflectionManager)

            Button(action: { showDeadlines = true }) {
                Image(systemName: "flag.fill")
                    .scaledFont(size: 18)
                    .foregroundColor(.ember.opacity(headerIconOpacity))
                    .headerHitArea()
            }
            .accessibilityLabel("데드라인")
            .accessibilityInputLabels([Text("데드라인"), Text("목표")])
            .accessibilityValue(
                deadlineManager.deadlines.isEmpty
                    ? "없음"
                    : "\(deadlineManager.deadlines.filter { !$0.isExpired() }.count)개"
            )
            .accessibilityHint("탭하여 데드라인 관리")

            Button(action: { showSettings = true }) {
                Image(systemName: "gearshape.fill")
                    .scaledFont(size: 20)
                    .foregroundColor(.ember.opacity(headerIconOpacity))
                    .headerHitArea()
            }
            .accessibilityLabel("시간 설정")
            .accessibilityHint("기상 및 취침 시간 설정")
            .accessibilityInputLabels([Text("설정"), Text("시간 설정")])
        }
        // 단추마다 누르는 자리를 44pt 로 넓혔다 — 그만큼 늘어난 바깥 여백은 되돌려 보이는 자리는 그대로.
        .padding(.trailing, -11)
        .padding(.vertical, -10)
    }

    private func title(for period: PeriodType) -> String {
        switch period {
        case .day:      return String(localized: "오늘")
        case .week:     return String(localized: "이번 주")
        case .month:    return String(localized: "이번 달")
        case .year:     return String(localized: "올해")
        case .freeTime: return String(localized: "남은 시간")
        case .deadline: return String(localized: "나의 목표")
        }
    }
}

#Preview {
    ContentView()
        .environmentObject(BedtimeManager())
        .environmentObject(DeadlineManager())
        .environmentObject(StoreManager())
        .environmentObject(ReflectionManager())
        .environmentObject(BedtimeExcuseManager())
        .environmentObject(FragmentManager())
        .environmentObject(NightManager())
        .environmentObject(FreeTimeManager())
}

private extension View {
    /// 머리줄 아이콘 단추의 누르는 자리 — 아이콘은 20pt 안팎이라 그대로 두면 손끝으로 누르기 어렵다.
    func headerHitArea() -> some View {
        frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
    }
}
