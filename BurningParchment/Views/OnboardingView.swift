// OnboardingView.swift
// 처음 연 사람이 이 앱에서 하는 일을 1분 안에 겪는다.
//   하루를 언제 마감하는지 답하고 → 그 30분 전까지 하루가 타는 것을 보고 → 그 불을 직접 끄고 → 조각이 한 달이 되는 것을 본다.
// 여기서 끈 불은 연습이라 기록에 남기지 않는다.
// 건너뛸 수 있고, 설정 ▸ 지원 ▸ '처음 안내 다시 보기' 에서 언제든 다시 본다.

import SwiftUI
import LeeoKit

struct BurningOnboardingView: View {
    /// 끝까지 보거나(false) 건너뛰면(true) 불린다
    let onFinish: (_ skipped: Bool) -> Void

    private enum Step: Int, CaseIterable { case time, burn, blow, piece }

    @EnvironmentObject private var bedtimeManager: BedtimeManager
    @StateObject private var detector = BlowDetector()
    @State private var step: Step = .time
    @State private var isHolding = false
    @State private var isOut = false
    @State private var wake = Date()
    @State private var bed = Date()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        GeometryReader { geo in
            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    if step != .piece {
                        Button("건너뛰기") { finish(skipped: true) }
                            .foregroundColor(.inkMuted)
                            .padding(.horizontal, 20)
                            .frame(minHeight: 44)
                            .accessibilityInputLabels([Text("건너뛰기"), Text("닫기")])
                    }
                }
                .frame(height: 52)

                ScrollView {
                    VStack(spacing: 28) {
                        // 시각을 묻는 장에는 그림이 없다 — 질문과 휠이 한눈에 들어와야 한다
                        if step != .time {
                            picture
                                .frame(height: geo.size.height * 0.44)
                                .frame(maxWidth: 420)
                        }
                        words
                    }
                    .padding(.horizontal, 28)
                    .padding(.top, step == .time ? geo.size.height * 0.08 : 12)
                    .padding(.bottom, 12)
                    .frame(maxWidth: .infinity)
                }
                .scrollBounceBehavior(.basedOnSize)
                // 불꽃과 연기는 위로 넘어 오르게 두고, 아래(점·단추 쪽)만 자른다
                .scrollClipDisabled()
                .mask { Rectangle().padding(.top, -200) }
                .id(step)
                .transition(.opacity)

                HStack(spacing: 8) {
                    ForEach(Step.allCases, id: \.self) { s in
                        Circle().fill(s == step ? Color.ember : Color.ink.opacity(0.18)).frame(width: 8, height: 8)
                    }
                }
                .opacity(showsNudge ? 0 : 1)   // 부는 동안 이 자리는 바람이 흐르는 길이다
                .accessibilityHidden(true)

                button
                    .padding(.horizontal, 28)
                    .padding(.top, 16)
                    .padding(.bottom, 24)
            }
        }
        .background(alignment: .bottom) {
            if showsNudge {
                BreathNudge(breath: detector.breath)
                    .ignoresSafeArea(edges: .bottom)
                    .transition(.opacity)
            }
        }
        .background(Color.appBackgroundWarm.ignoresSafeArea())
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.45), value: step)
        .sensoryFeedback(.impact(weight: .heavy), trigger: isOut) { _, out in out }
        .onAppear {
            wake = Self.date(bedtimeManager.wakeHour, bedtimeManager.wakeMinute)
            bed = Self.date(bedtimeManager.bedtimeHour, bedtimeManager.bedtimeMinute)
        }
        .onChange(of: detector.extinguish) { _, value in if value >= 1 { putOut() } }
        .onChange(of: step) { _, step in
            if step == .blow { Task { await detector.start() } }
        }
        .onChange(of: scenePhase) { _, phase in
            guard step == .blow, !isOut else { return }
            // 권한 창이 떠도 .inactive 가 되므로 그때는 멈추지 않는다
            if phase == .active { Task { await detector.start() } }
            if phase == .background { detector.stop() }
        }
        .onDisappear { detector.stop() }
    }

    private var showsNudge: Bool { step == .blow && !isOut && detector.availability == .listening }

    /// 불을 끄는 시각 — 답한 마감 시각의 30분 전. 실제 알림과 불 끄기가 열리는 때와 같다.
    private var blowDate: Date { bed.addingTimeInterval(-BedtimeManager.blowOutWindowSeconds) }
    private var blowTime: String { TimeFormat.short(blowDate) }

    // MARK: - 그림

    @ViewBuilder
    private var picture: some View {
        switch step {
        case .burn:  OnboardingDay(wake: bedtimeManager.wakeHour * 60 + bedtimeManager.wakeMinute,
                                   blow: Calendar.current.component(.hour, from: blowDate) * 60
                                       + Calendar.current.component(.minute, from: blowDate))
        case .blow:
            OnboardingFire(extinguish: detector.extinguish, breath: detector.breath, isHolding: isHolding, isOut: isOut,
                           onHeld: putOut)
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0)
                    .onChanged { _ in if !isHolding { isHolding = true } }
                    .onEnded { _ in isHolding = false })
                .accessibilityElement()
                .accessibilityLabel("하루를 마감할 시간이에요. 지금 한번 꺼 보세요")
                .accessibilityAddTraits(.isButton)
                .accessibilityAction(named: "후 불어 보기", putOut)
                .accessibilityAction(.default, putOut)
                .accessibilityIdentifier("onboarding.fire")
        case .piece: OnboardingMonth()
        case .time: EmptyView()
        }
    }

    // MARK: - 말

    @ViewBuilder
    private var words: some View {
        switch step {
        case .burn:
            text("하루는 모르는 사이에 타요",
                 "일어난 순간부터 잠들 시각까지 오늘이라는 종이가 타요. 남은 종이가 남은 하루예요")
        case .blow:
            if isOut {
                text("불이 꺼졌어요", "쉴 자격이 충분해요")
            } else {
                text("\(blowTime), 후 불어 불을 꺼요",
                     "하루를 마감할 시간이에요. 지금 한번 꺼 보세요")
                Text(detector.availability == .unknown ? "입김의 세기만 확인하고 소리는 녹음하지 않아요"
                                                       : "불을 길게 눌러도 꺼져요")
                    .font(.body)
                    .foregroundColor(.inkMuted.opacity(0.8))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        case .piece:
            text("꺼진 불은 조각으로 남아요", "불을 끈 밤마다 한 조각씩, 한 달이 한 장이 돼요")
            Text("놓친 밤에는 까닭을 골라요. 그날 저녁, 약속으로 다시 알려 드려요")
                .font(.body)
                .foregroundColor(.inkMuted)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        case .time:
            text("하루를 보통 몇 시에 마감하세요?", "30분 전인 \(blowTime)에 불을 끄라고 알려 드릴게요. 언제든 설정에서 바꿀 수 있어요")
            DatePicker("하루를 보통 몇 시에 마감하세요?", selection: $bed, displayedComponents: .hourAndMinute)
                .datePickerStyle(.wheel)
                .labelsHidden()
                // 휠은 폭이 320 으로 정해져 있다. 화면 확대를 쓰는 폰(폭 320)에서 장 전체를 옆으로 밀지 않게 한다
                .frame(minWidth: 0, maxWidth: .infinity)
            DatePicker("보통 몇 시에 일어나세요?", selection: $wake, displayedComponents: .hourAndMinute)
                .font(.body)
                .foregroundColor(.ink)
                .tint(.ember)
                .frame(maxWidth: 420)
        }
    }

    private func text(_ title: LocalizedStringKey, _ detail: LocalizedStringKey) -> some View {
        VStack(spacing: 12) {
            Text(title)
                .font(.system(.title2, design: .serif).weight(.semibold))
                .foregroundColor(.ember)
                .accessibilityAddTraits(.isHeader)
            Text(detail).font(.body).foregroundColor(.ink)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - 단추

    /// 불을 끄는 장에서는 마이크를 켜면 단추가 물러난다 — 넘어가는 길은 불을 끄는 것이다
    private var button: some View {
        // 불 끄는 장에는 단추가 없다 — 들어서자마자 불면 된다
        let waits = step == .blow
        return Button(action: next) {
            Text(step == .piece ? "시작하기" : "다음")
                .font(.headline)
                .foregroundColor(.onEmber)
                .frame(maxWidth: .infinity, minHeight: 50)
                .background(Capsule().fill(Color.ember))
        }
        .opacity(waits ? 0 : 1)
        .disabled(waits)
        .accessibilityHidden(waits)
        .accessibilityIdentifier("onboarding.next")
    }

    private func next() {
        switch step {
        case .burn:  step = .blow
        case .blow:  break
        case .piece: finish(skipped: false)
        case .time:
            let cal = Calendar.current
            bedtimeManager.updateSettings(
                wakeHour: cal.component(.hour, from: wake), wakeMinute: cal.component(.minute, from: wake),
                bedHour: cal.component(.hour, from: bed), bedMinute: cal.component(.minute, from: bed))
            step = .burn
        }
    }

    private func putOut() {
        guard step == .blow, !isOut else { return }
        isOut = true
        isHolding = false
        detector.stop()
        LeeoAnalyticsCenter.track(.custom(name: "onboarding_blown", parameters: [:]))
        Task {
            try? await Task.sleep(for: .seconds(2.4))
            step = .piece
        }
    }

    private func finish(skipped: Bool) {
        detector.stop()
        onFinish(skipped)
    }

    private static func date(_ hour: Int, _ minute: Int) -> Date {
        Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: Date()) ?? Date()
    }
}

// MARK: - 1. 하루가 탄다

/// 기상부터 취침까지를 몇 초에 태운다
private struct OnboardingDay: View {
    let wake: Int
    /// 불을 끄는 시각. 종이는 여기까지만 탄다
    let blow: Int
    private static let seconds = 7.0
    @State private var start = Date()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.flameKind) private var flameKind

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { timeline in
            let t = timeline.date.timeIntervalSince(start)
            // 거의 다 탄 자리에서 멈추고 불만 남는다 — 다음 장에서 끌 불이다
            let progress = reduceMotion ? 0.6 : min(max(t / Self.seconds, 0), 1) * 0.9
            let phase = reduceMotion ? 1 : t * 1.5
            VStack(spacing: 18) {
                GeometryReader { geo in
                    ZStack {
                        CycleParchment.paper(progress: progress, phase: phase)
                            .shadow(color: .appShadow.opacity(0.4), radius: 10, y: 6)
                        if progress > 0.01 {
                            FlameView(kind: flameKind,
                                      points: BurningParchmentView.burnLinePoints(pw: geo.size.width, ph: geo.size.height,
                                                                                  progress: progress, phase: phase),
                                      normal: BurningParchmentView.burnNormal(pw: geo.size.width, ph: geo.size.height),
                                      phase: phase)
                        }
                    }
                }
                .burnPicture()
                Text(clock(progress / 0.9))
                    .font(.system(.title, design: .serif).weight(.light))
                    .monospacedDigit()
                    .foregroundColor(.ember)
            }
        }
        .accessibilityHidden(true)
    }

    private func clock(_ fraction: Double) -> String {
        let length = (blow - wake + 1440) % 1440
        // 10분씩 넘어가다 불을 끄는 시각에 정확히 멈춘다
        let minute = (wake + (fraction >= 1 ? length : Int(Double(length) * fraction) / 10 * 10)) % 1440
        return TimeFormat.short(hour: minute / 60, minute: minute % 60)
    }
}

// MARK: - 2. 어제의 불

private struct OnboardingFire: View {
    let extinguish: Double
    let breath: Double
    let isHolding: Bool
    let isOut: Bool
    let onHeld: () -> Void

    private static let burnt = 0.955
    @State private var held = 0.0
    @State private var start = Date()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.parchmentStyle) private var style
    @Environment(\.flameKind) private var flameKind

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { timeline in
            GeometryReader { geo in
                let room: CGFloat = 40
                let inner = CGSize(width: max(geo.size.width - room * 2, 1), height: max(geo.size.height - room * 2, 1))
                ZStack {
                    FragmentScrapView(burnProgress: Self.burnt, edgePhase: 12).padding(room)
                    FlameView(kind: flameKind,
                              points: FragmentScrapView.edgePoints(burnProgress: Self.burnt, edgePhase: 12, in: inner)
                                .map { CGPoint(x: $0.x + room, y: $0.y + room) },
                              normal: FragmentScrapView.edgeNormal,
                              phase: timeline.date.timeIntervalSince(start) * 1.5,
                              intensity: isOut ? 0 : 1 - max(extinguish, held) * 0.9,
                              breath: max(breath, isHolding ? 0.5 : 0), scale: 1.4)
                        .flameTint(style)
                }
            }
            .burnPicture()
        }
        .task(id: isHolding) {
            // 누르는 동안 사그라들고, 떼면 되살아난다
            while !Task.isCancelled, !isOut, isHolding || held > 0 {
                try? await Task.sleep(for: .milliseconds(33))
                held = min(max(held + (isHolding ? 0.033 : -0.02), 0), 1)
                if held >= 1 { return onHeld() }
            }
        }
    }
}

// MARK: - 3. 조각이 한 달이 된다

private struct OnboardingMonth: View {
    @State private var landing: Int? = 1
    @State private var landingStart: Date?
    @State private var filled = 1
    @State private var landed = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private static let lateDays: Set<Int> = [9, 18]

    /// 이번 달의 첫날부터 하루씩 채워 본 예시
    private var sheet: NightSheet {
        let cal = Calendar.current
        let month = cal.dateInterval(of: .month, for: Date())?.start ?? Date()
        func bed(_ day: Int) -> Date { cal.date(bySettingHour: 23, minute: 0, second: 0, of: month.addingTimeInterval(Double(day - 1) * 86400 + 43200)) ?? month }
        let days = 1...max(filled, 1)
        let pieces = days.filter { !Self.lateDays.contains($0) }.map {
            ParchmentFragment(bedtimeDate: bed($0), burnProgress: 0.96, remainingSeconds: 900, edgePhase: Double($0))
        }
        let late = days.filter(Self.lateDays.contains).map { day in
            var night = NightRecord(bedtimeDate: bed(day), wakeDate: bed(day).addingTimeInterval(8 * 3600))
            night.charredSeconds = 2700
            return night
        }
        return NightSheet(month: month, fragments: pieces, nights: late,
                          tonight: cal.startOfDay(for: bed(min(filled + 1, 28))),
                          mirrored: LayoutDirection.ofAppLanguage == .rightToLeft)
    }

    var body: some View {
        let sheet = sheet
        ZStack {
            NightSheetView(sheet: sheet, landing: landing)
            if let landing, let landingStart {
                TimelineView(.animation) { timeline in
                    NightPieceView(sheet: sheet, day: landing, elapsed: timeline.date.timeIntervalSince(landingStart))
                }
            }
        }
        .aspectRatio(NightSheetView.aspect(rows: sheet.rows), contentMode: .fit)
        .frame(maxHeight: .infinity)
        .sensoryFeedback(.impact(weight: .medium), trigger: landed)
        .accessibilityHidden(true)
        .task {
            guard !reduceMotion else {
                landing = nil
                filled = 27
                return
            }
            do {
                try await Task.sleep(for: .seconds(0.5))
                landingStart = Date()
                try await Task.sleep(for: .seconds(NightPieceView.flight))
                landed += 1
                try await Task.sleep(for: .seconds(NightPieceView.cooling))
                landing = nil
                while filled < 27 {
                    try await Task.sleep(for: .milliseconds(90))
                    filled += 1
                }
            } catch {}
        }
    }
}

#Preview {
    BurningOnboardingView { _ in }
        .environmentObject(BedtimeManager())
}
