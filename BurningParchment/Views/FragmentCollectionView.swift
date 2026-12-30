// FragmentCollectionView.swift
// 이어 붙인 밤 — 불을 끈 밤의 조각을 달마다 한 장의 양피지로 잇는다. 조각을 누르면 그날의 한 줄이 나온다.

import SwiftUI
import LeeoKit

struct FragmentCollectionView: View {
    @EnvironmentObject var fragmentManager: FragmentManager
    @EnvironmentObject var reflectionManager: ReflectionManager
    @EnvironmentObject var bedtimeManager: BedtimeManager
    @EnvironmentObject var nightManager: NightManager
    @EnvironmentObject var excuseManager: BedtimeExcuseManager
    @EnvironmentObject var storeManager: StoreManager
    @Environment(\.dismiss) private var dismiss

    @State private var month = Date()
    @State private var picked: Int?
    @State private var sharing: FragmentShareSheet.Content?
    @State private var showPaywall = false
    @State private var confirmDelete = false

    private var tonight: Date {
        let bed = bedtimeManager.currentBedDate
        return bed == .distantFuture ? Date() : ParchmentFragment.nightDate(ofBedtime: bed)
    }

    private var sheet: NightSheet {
        NightSheet(month: month, fragments: fragmentManager.fragments, nights: nightManager.answered, tonight: tonight,
                   mirrored: LayoutDirection.ofAppLanguage == .rightToLeft)
    }

    var body: some View {
        let sheet = sheet
        NavigationStack {
            ZStack {
                Color.appBackgroundWarm.ignoresSafeArea()

                if sheet.first == nil {
                    emptyState
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 0) {
                            monthBar(sheet)
                            headline(sheet)
                                .padding(.horizontal, 24)
                                .padding(.top, 18)
                            weekdays
                                .padding(.horizontal, 10 + NightSheetView.margin)
                                .padding(.top, 14)
                            parchment(sheet)
                                .padding(.horizontal, 10)
                            detail(sheet)
                                .padding(.horizontal, 24)
                                .padding(.top, 18)
                            reportLink
                                .padding(.horizontal, 24)
                                .padding(.top, 24)
                                .padding(.bottom, 40)
                        }
                        .frame(maxWidth: 560)
                        .frame(maxWidth: .infinity)
                    }
                }
            }
            .leeoDepth(sharing != nil || showPaywall)
            .navigationTitle("이어 붙인 밤")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    if sheet.keptCount > 0 {
                        Button { share(.month(sheet)) } label: {
                            Label("이미지 공유", systemImage: "square.and.arrow.up")
                        }
                        .foregroundColor(.ember)
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { dismiss() } label: { Label("닫기", systemImage: "xmark") }
                        .foregroundColor(.ember)
                }
            }
            .sheet(item: $sharing) { FragmentShareSheet(content: $0) }
            .sheet(isPresented: $showPaywall) {
                PaywallView(reason: .fragmentExport)
                    .environmentObject(storeManager)
            }
        }
        .onAppear(perform: open)
    }

    // MARK: - 달

    private func monthBar(_ sheet: NightSheet) -> some View {
        HStack {
            monthButton(-1, "chevron.backward", "이전 달")
            Spacer()
            Text(TimeFormat.formatter("yMMMM").string(from: sheet.month))
                .font(.system(.title3, design: .serif).weight(.semibold))
                .foregroundColor(.ink)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            monthButton(1, "chevron.forward", "다음 달")
        }
        .padding(.horizontal, 12)
        .padding(.top, 4)
    }

    private func monthButton(_ step: Int, _ icon: String, _ label: LocalizedStringKey) -> some View {
        let target = neighbour(step)
        return Button { move(step) } label: {
            Image(systemName: icon)
                .font(.body.weight(.semibold))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .foregroundColor(.ember)
        .opacity(target == nil ? 0.2 : 1)
        .disabled(target == nil)
        .accessibilityLabel(label)
    }

    /// 첫 조각의 달부터 이번 달까지만 넘긴다
    private func neighbour(_ step: Int) -> Date? {
        let cal = Calendar.current
        guard let target = cal.date(byAdding: .month, value: step, to: sheet.month),
              let first = sheet.first,
              cal.compare(target, to: first, toGranularity: .month) != .orderedAscending,
              cal.compare(target, to: tonight, toGranularity: .month) != .orderedDescending else { return nil }
        return target
    }

    private func move(_ step: Int) {
        guard let target = neighbour(step) else { return }
        withAnimation(.easeInOut(duration: 0.3)) {
            picked = nil
            month = target
        }
    }

    private func headline(_ sheet: NightSheet) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("\(sheet.keptCount)번의 밤을 이어 붙였어요")
                .font(.system(.title2, design: .serif).weight(.semibold))
                .foregroundColor(.ember)
                .leeoRolling(sheet.keptCount)
            Group {
                if let gain = monthGain(sheet) {
                    Text("지난달 이맘때보다 \(gain)번 많아요")
                } else {
                    Text("불을 끈 밤마다 한 조각씩, 한 달이 한 장이 돼요")
                }
            }
                .font(.system(.body, design: .serif))
                .foregroundColor(.inkMuted.opacity(0.85))
            if sheet.lateSeconds > 0 {
                Text("이 달은 내일에서 \(BurningParchmentView.durationString(sheet.lateSeconds)) 빌려 썼어요")
                    .font(.system(.body, design: .serif).weight(.medium))
                    .foregroundColor(.ink)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    /// 이번 달을 보고 있고, 지난달보다 나아졌을 때만
    private func monthGain(_ sheet: NightSheet) -> Int? {
        guard Calendar.current.isDate(tonight, equalTo: sheet.month, toGranularity: .month),
              let gain = NightWeek(fragments: fragmentManager.fragments, nights: nightManager.answered,
                                   tonight: tonight)?.monthGain, gain > 0 else { return nil }
        return gain
    }

    // MARK: - 양피지

    private var weekdays: some View {
        let cal = Calendar.current
        let symbols = cal.veryShortStandaloneWeekdaySymbols
        return HStack(spacing: 0) {
            ForEach(0..<7, id: \.self) { i in
                Text(symbols[(i + cal.firstWeekday - 1) % 7])
                    .frame(maxWidth: .infinity)
            }
        }
        .font(.system(.body, design: .serif))
        .foregroundColor(.inkMuted.opacity(0.7))
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .accessibilityHidden(true)
    }

    private func parchment(_ sheet: NightSheet) -> some View {
        ZStack {
            NightSheetStage(sheet: sheet, newest: fragmentManager.fragments.first, picked: picked)
                .id(sheet.month)
                .transition(.opacity)
            buttons(sheet)
        }
        .aspectRatio(NightSheetView.aspect(rows: sheet.rows), contentMode: .fit)
        .simultaneousGesture(DragGesture(minimumDistance: 30).onEnded { drag in
            guard abs(drag.translation.width) > abs(drag.translation.height) * 1.5 else { return }
            let forward = (drag.translation.width < 0) != sheet.mirrored
            move(forward ? 1 : -1)
        })
    }

    private func buttons(_ sheet: NightSheet) -> some View {
        GeometryReader { geo in
            let w = (geo.size.width - NightSheetView.margin * 2) / 7
            let h = (geo.size.height - NightSheetView.margin * 2) / CGFloat(sheet.rows)
            ForEach((Array(sheet.fragments.keys) + Array(sheet.late.keys)).sorted(), id: \.self) { day in
                Button {
                    withAnimation(.easeOut(duration: 0.2)) { picked = picked == day ? nil : day }
                } label: {
                    Color.clear.frame(width: w, height: h).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(TimeFormat.formatter("yMdE").string(from: sheet.date(of: day)))
                .accessibilityValue(([sheet.late[day].map(lateCaption)].compactMap { $0 } + lines(sheet, day))
                    .joined(separator: ", "))
                .accessibilityAddTraits(picked == day ? .isSelected : [])
                .position(NightSheetView.center(of: sheet.index(of: day), rows: sheet.rows, in: geo.size))
            }
        }
        .burnPicture()
    }

    // MARK: - 돌아보기

    private var reportLink: some View {
        NavigationLink {
            NightReportView(mine: NightReport(records: nightManager.answered, excuses: excuseManager.excuses,
                                              fragments: fragmentManager.fragments))
                .environmentObject(storeManager)
        } label: {
            HStack {
                Text("왜 늦었고, 뭐가 통했나요?")
                    .font(.system(.body, design: .serif).weight(.medium))
                    .foregroundStyle(Color.ink)
                Spacer()
                Image(systemName: "chevron.forward").foregroundStyle(Color.ember)
            }
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 14).fill(Color.ink.opacity(0.05)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - 그날의 한 줄

    /// 그날 저녁에 남긴 회고와, 예전에 조각 뒷면에 적어 둔 글
    private func lines(_ sheet: NightSheet, _ day: Int) -> [String] {
        let date = sheet.date(of: day)
        var lines = reflectionManager.reflections
            .filter { Calendar.current.isDate($0.date, inSameDayAs: date) }
            .map(\.text)
        if let f = sheet.fragments[day], f.isBackWritten { lines.append(f.phrase) }
        return lines.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    /// 구멍에 남은 이유 — "폰을 보다가 · 47분 넘겨 탔어요"
    private func lateCaption(_ night: NightRecord) -> String {
        let over = String(localized: "\(BurningParchmentView.durationString(night.charredSeconds)) 넘겨 탔어요")
        guard let excuse = excuseManager.excuse(onNight: night.nightDate) else { return over }
        return (excuse.snag?.label ?? excuse.reason) + TimeFormat.separator + over
    }

    @ViewBuilder
    private func detail(_ sheet: NightSheet) -> some View {
        if let picked, let fragment = sheet.fragments[picked] {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 0) {
                    Text(fragment.dateString)
                        .font(.system(.body, design: .serif))
                        .foregroundColor(.inkMuted)
                    Spacer()
                    Button { share(.card(fragment, line: lines(sheet, picked).first, sheet: sheet)) } label: {
                        Image(systemName: "square.and.arrow.up").frame(width: 44, height: 44)
                    }
                    .foregroundColor(.ember)
                    .accessibilityLabel("조각 카드로 공유")
                    Button { confirmDelete = true } label: {
                        Image(systemName: "trash").frame(width: 44, height: 44)
                    }
                    .foregroundColor(.inkMuted)
                    .accessibilityLabel("조각 버리기")
                }
                ForEach(Array(lines(sheet, picked).enumerated()), id: \.offset) { _, line in
                    Text(line)
                        .font(.system(.title3, design: .serif).weight(.medium))
                        .foregroundColor(.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(fragment.longCaption)
                    .font(.system(.body, design: .serif))
                    .foregroundColor(.inkMuted.opacity(0.85))
            }
            .confirmationDialog("이 조각을 버릴까요?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("버리기", role: .destructive) {
                    self.picked = nil
                    fragmentManager.delete(fragment)
                }
                Button("취소", role: .cancel) {}
            }
        } else if let picked, let night = sheet.late[picked] {
            VStack(alignment: .leading, spacing: 10) {
                Text(TimeFormat.formatter("yMdE").string(from: night.nightDate))
                    .font(.system(.body, design: .serif))
                    .foregroundColor(.inkMuted)
                Text(lateCaption(night))
                    .font(.system(.title3, design: .serif).weight(.medium))
                    .foregroundColor(.ink)
                if let promise = excuseManager.excuse(onNight: night.nightDate)?.nextAction, !promise.isEmpty {
                    Label(promise, systemImage: "arrow.turn.down.right")
                        .font(.system(.body, design: .serif))
                        .foregroundColor(.ember)
                }
                ForEach(Array(lines(sheet, picked).enumerated()), id: \.offset) { _, line in
                    Text(line)
                        .font(.system(.body, design: .serif))
                        .foregroundColor(.inkMuted)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        } else if sheet.cells.contains(.tonight) {
            hint("오늘 밤 불을 끄면 이 달의 다음 조각이 붙어요")
        } else if sheet.keptCount > 0 {
            hint("조각을 누르면 그날의 한 줄이 보여요")
        }
    }

    private func hint(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(.system(.body, design: .serif))
            .foregroundColor(.inkMuted.opacity(0.85))
            .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - 열기 · 공유

    private func open() {
        month = tonight
        // 달이 바뀐 날 아침에 답했으면 어젯밤 조각은 지난달에 붙는다
        if let newest = fragmentManager.fragments.first,
           let lastNight = Calendar.current.date(byAdding: .day, value: -1, to: tonight),
           newest.nightDate >= Calendar.current.startOfDay(for: lastNight) {
            month = newest.nightDate
        }
    }

    private func share(_ content: FragmentShareSheet.Content) {
        if storeManager.hasPlus { sharing = content } else { showPaywall = true }
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label {
                Text("아직 모은 조각이 없어요")
                    .font(.system(.title3, design: .serif).weight(.medium))
                    .foregroundColor(.ember.opacity(0.85))
            } icon: {
                Image(systemName: "wind")
                    .foregroundColor(.ember.opacity(0.5))
            }
        } description: {
            Text("취침 30분 전부터 타는 양피지에 후 불어\n불을 끄고 남은 조각을 모아둘 수 있어요")
                .foregroundColor(.inkMuted.opacity(0.7))
        }
        .padding(.horizontal, 16)
    }
}

// MARK: - Captions

extension ParchmentFragment {
    var shortCaption: String {
        isFellAsleep ? String(localized: "저절로 꺼진 조각") : String(localized: "\(remainingMinutes)분 남기고")
    }

    var longCaption: String {
        isFellAsleep
            ? String(localized: "제시간에 잠들어 불이 저절로 꺼졌어요")
            : String(localized: "\(remainingMinutes)분을 남기고 불을 껐어요")
    }
}
