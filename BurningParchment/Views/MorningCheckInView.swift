// MorningCheckInView.swift
// 아침 확인 — 어젯밤 무엇이 걸렸는지 고르고, 오늘 바꿔 볼 하나를 고른다. 두 번 누르면 끝난다.
//
// 불 끄는 걸 잊고 잠든 사람이 많다. 깨어 있던 흔적이 없으면 그쪽을 먼저 묻고, 늦은 이유는 접어 둔다.
// 그을음은 답한 만큼만 남는다. 답하지 않고 닫으면 그을음 없이 넘어간다.
// 제시간에 잠들었으면 불을 끄지 못했어도 "저절로 꺼진 조각"을 준다.
// 고른 약속은 저녁의 첫 알림과 오늘 화면으로 돌아온다 (→ NightNotice, ContentView.eveningActions).

import SwiftUI
import LeeoKit

struct MorningCheckIn: Identifiable {
    let night: DateInterval
    /// 건강 앱이 알려 준 잠든 시각
    var sleptAt: Date?
    var id: Date { night.start }
}

struct MorningCheckInView: View {
    let night: DateInterval
    /// 제시간에 잠들어 조각이 붙었다
    let onKept: () -> Void

    @EnvironmentObject var bedtimeManager:  BedtimeManager
    @EnvironmentObject var nightManager:    NightManager
    @EnvironmentObject var fragmentManager: FragmentManager
    @EnvironmentObject var excuseManager:   BedtimeExcuseManager
    @Environment(\.dismiss) private var dismiss

    private let knownSleptAt: Date?
    @State private var sleptAt: Date
    @State private var snag: NightSnag?
    @State private var ownPromise = ""
    /// 폰이 멈춘 때로 짐작한 잠든 시각
    @State private var guess: Date?
    @State private var canAskMotion = SleepMotion.canAsk
    /// 늦은 이유를 펼쳤는가
    @State private var wasLate = false

    init(checkIn: MorningCheckIn, onKept: @escaping () -> Void = {}) {
        night = checkIn.night
        self.onKept = onKept
        knownSleptAt = checkIn.sleptAt
        _sleptAt = State(initialValue: checkIn.sleptAt ?? checkIn.night.start.addingTimeInterval(30 * 60))
    }

    private var nightDate: Date { ParchmentFragment.nightDate(ofBedtime: night.start) }

    /// 잠든 시각으로 고를 수 있는 범위 — 취침 시각부터 기상 시각(또는 지금)까지
    private var sleepRange: ClosedRange<Date> {
        night.start...max(min(night.end, Date()), night.start.addingTimeInterval(60))
    }

    private var lateSeconds: TimeInterval {
        NightRecord(bedtimeDate: night.start, wakeDate: night.end).lateSeconds(sleptAt: sleptAt)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 28) {
                    if let snag { promiseStep(snag) } else { askStep }
                }
                .padding(.horizontal, 24)
                .padding(.top, 16)
                .padding(.bottom, 40)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Color.appBackgroundWarm.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("나중에") { dismiss() }
                        .foregroundColor(.inkMuted)
                }
            }
        }
        .animation(.easeInOut(duration: 0.25), value: snag)
        .animation(.easeInOut(duration: 0.25), value: wasLate)
        .sensoryFeedback(.selection, trigger: snag)
        .onAppear {
            let record = nightManager.record(forBedtime: night.start)
            let guess = knownSleptAt ?? record?.suggestedSleepAt ?? sleptAt
            wasLate = knownSleptAt != nil || record?.hasAwakeTrace == true
            sleptAt = min(max(guess, sleepRange.lowerBound), sleepRange.upperBound)
        }
        .task { if SleepMotion.isAuthorized { await guessFromMotion() } }
    }

    // MARK: - 1. 뭐가 걸렸나

    private var askStep: some View {
        VStack(spacing: 28) {
            if let guess {
                title("\(TimeFormat.short(guess))쯤 잠든 것 같아요. 맞나요?")
            } else if wasLate {
                title("어젯밤은 어땠나요?")
            } else {
                VStack(spacing: 10) {
                    title("불 끄는 걸 깜빡하고 잠들었나요?")
                    Text("괜찮아요. 제시간에 잤다면 불은 저절로 꺼지고, 어젯밤 조각도 그대로 붙어요")
                        .font(.system(.body, design: .serif))
                        .foregroundColor(.inkMuted)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Button { sleptOnTime() } label: {
                Text("제시간에 잤어요").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .tint(.ember)
            .foregroundStyle(Color.onEmber)

            if wasLate { lateReasons } else {
                Button("늦게 잤어요") { wasLate = true }
                    .font(.body)
                    .foregroundColor(.inkMuted)
                    .frame(minHeight: 44)
            }

            if canAskMotion { motionOffer }
        }
    }

    /// 권한은 쓸모가 보이는 이 자리에서, 누를 때만 묻는다
    private var motionOffer: some View {
        VStack(spacing: 6) {
            Button("잠든 시각을 대신 짐작해 드릴까요?") { Task { await guessFromMotion() } }
                .font(.body.weight(.medium))
                .foregroundColor(.ember)
                .frame(minHeight: 44)
            Text("폰이 마지막으로 움직인 시각만 봐요. 기록은 폰 밖으로 나가지 않아요")
                .font(.body)
                .foregroundColor(.inkMuted)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func guessFromMotion() async {
        let before = sleptAt
        let motion = await SleepMotion.sleepOnset(in: night)
        canAskMotion = SleepMotion.canAsk
        // 건강 앱 기록이 더 정확하고, 그새 직접 고쳤거나 답했으면 그 답이 먼저다
        guard let motion, knownSleptAt == nil, snag == nil, sleptAt == before else { return }
        // 이 앱을 보고 있던 때보다 이르게 짐작하지 않는다
        let record = nightManager.record(forBedtime: night.start)
        let slept = max(motion, record?.suggestedSleepAt ?? motion)
        withAnimation(.easeInOut(duration: 0.25)) {
            guess = slept
            sleptAt = min(max(slept, sleepRange.lowerBound), sleepRange.upperBound)
            wasLate = lateSeconds > 0
        }
    }

    private var lateReasons: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("늦게 잤다면, 뭐가 걸렸나요?")
                .font(.system(.title3, design: .serif).weight(.medium))
                .foregroundColor(.ink)

            VStack(alignment: .leading, spacing: 4) {
                DatePicker("잠든 시각", selection: $sleptAt, in: sleepRange, displayedComponents: .hourAndMinute)
                    .foregroundColor(.ink)
                Text(lateSeconds > 0
                     ? String(localized: "\(BurningParchmentView.durationString(lateSeconds)) 넘겨 탔어요")
                     : String(localized: "10분 안쪽은 제시간으로 쳐요"))
                    .foregroundColor(.ember)
            }
            .font(.body)
            .padding(.bottom, 4)

            ForEach(NightSnag.allCases) { snag in
                choice(snag.label, icon: snag.icon) { pick(snag) }
            }
        }
    }

    private func sleptOnTime() {
        nightManager.resolve(night, outcome: .reported, sleptAt: night.start)
        fragmentManager.add(.fellAsleep(bedtimeDate: night.start))
        onKept()
        finish()
    }

    private func pick(_ picked: NightSnag) {
        guard lateSeconds > 0 else { return sleptOnTime() }
        if let knownSleptAt, knownSleptAt == sleptAt {
            nightManager.resolve(night, outcome: .health, healthOnset: sleptAt)
        } else {
            nightManager.resolve(night, outcome: .reported, sleptAt: sleptAt)
        }
        excuseManager.note(picked, onNight: nightDate)
        LeeoAnalyticsCenter.track(.custom(name: "morning_answered", parameters: [:]))
        snag = picked
    }

    private func finish() {
        LeeoAnalyticsCenter.track(.custom(name: "morning_answered", parameters: [:]))
        bedtimeManager.refreshNotices()
        dismiss()
    }

    // MARK: - 2. 오늘은 뭘 바꿀까

    private func promiseStep(_ snag: NightSnag) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("그런 밤도 있어요. 자책하지 않아도 돼요")
                .font(.system(.body, design: .serif))
                .foregroundColor(.ink)
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            title("오늘은 뭘 바꿔 볼까요?")
            Text("고르면 오늘 저녁에 다시 알려 드려요")
                .font(.system(.body, design: .serif))
                .foregroundColor(.inkMuted)
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)
                .padding(.bottom, 8)

            ForEach(snag.promises, id: \.self) { promise in
                choice(promise) { keep(promise, for: snag) }
            }

            TextField("직접 적기", text: $ownPromise)
                .font(.system(.body, design: .serif))
                .foregroundColor(.ink)
                .submitLabel(.done)
                .onSubmit { keep(ownPromise, for: snag) }
                .padding(16)
                .background(card)
        }
    }

    private func keep(_ promise: String, for snag: NightSnag) {
        guard !promise.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        excuseManager.note(snag, promise: promise, onNight: nightDate)
        LeeoAnalyticsCenter.track(.custom(name: "promise_picked", parameters: [:]))
        bedtimeManager.refreshNotices()
        dismiss()
    }

    // MARK: - Parts

    private func title(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(.system(.title2, design: .serif).weight(.semibold))
            .foregroundColor(.ember)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .accessibilityAddTraits(.isHeader)
    }

    private func choice(_ text: String, icon: String? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                if let icon {
                    Image(systemName: icon).foregroundColor(.ember).frame(width: 28)
                }
                Text(text)
                    .font(.system(.body, design: .serif).weight(.medium))
                    .foregroundColor(.ink)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .padding(16)
            .background(card)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var card: some View {
        RoundedRectangle(cornerRadius: 14).fill(Color.ink.opacity(0.05))
    }
}
