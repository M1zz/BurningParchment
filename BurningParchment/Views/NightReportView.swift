// NightReportView.swift
// 왜 늦었고 뭐가 통했나 — 걸린 이유는 누구나, 약속의 결과는 Pro.
// 기록이 모자라면 예시를 예시라고 밝히고 보여 준다.

import SwiftUI
import LeeoKit

struct NightReportView: View {
    let mine: NightReport
    @EnvironmentObject private var storeManager: StoreManager
    @State private var showPaywall = false

    private var isSample: Bool { !mine.isReady }
    private var report: NightReport { isSample ? .sample : mine }
    private var isLocked: Bool { !isSample && !storeManager.isPro }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                if isSample { sampleNote }
                snags
                promises.leeoStagger(2)
            }
            .padding(24)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .background(Color.appBackgroundWarm.ignoresSafeArea())
        .navigationTitle("넘겨 탄 밤 돌아보기")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showPaywall) {
            PaywallView(reason: .promises).environmentObject(storeManager)
        }
        .onAppear { LeeoAnalyticsCenter.track(.custom(name: "night_report_opened", parameters: [:])) }
    }

    private var sampleNote: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("예시예요. 넘겨 탄 밤을 \(NightReport.needed)번 답하면 내 기록으로 바뀌어요")
                .fontWeight(.medium)
                .foregroundStyle(Color.ink)
            Text("지금까지 \(mine.total)번 답했어요").foregroundStyle(Color.inkMuted)
        }
        .font(.system(.body, design: .serif))
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 14).strokeBorder(Color.ember.opacity(0.4)))
    }

    // MARK: - 자주 걸린 것

    @ViewBuilder
    private var snags: some View {
        if let top = report.snags.first {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("가장 자주 걸린 것")
                        .font(.system(.body, design: .serif)).foregroundStyle(Color.inkMuted)
                    Text(top.snag.label)
                        .font(.system(.largeTitle, design: .serif).weight(.semibold)).foregroundStyle(Color.ember)
                    Text("넘겨 탄 \(report.total)번 중 \(top.count)번")
                        .font(.system(.title3, design: .serif)).foregroundStyle(Color.ink)
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
                .leeoStagger(0)

                VStack(spacing: 14) {
                    ForEach(report.snags) { bar($0, of: top.count) }
                }
                .leeoStagger(1)
            }
        }
    }

    private func bar(_ item: NightReport.Snag, of most: Int) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label(item.snag.label, systemImage: item.snag.icon)
                Spacer()
                Text(item.count, format: .number).monospacedDigit()
            }
            .font(.system(.body, design: .serif))
            .foregroundStyle(Color.ink)
            GeometryReader { geo in
                Capsule().fill(item.count == most ? Color.ember : Color.ink.opacity(0.28))
                    .frame(width: geo.size.width * CGFloat(item.count) / CGFloat(max(most, 1)))
            }
            .frame(height: 8)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - 통한 약속

    private var promises: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("실제로 통한 약속")
                .font(.system(.title3, design: .serif).weight(.semibold))
                .foregroundStyle(Color.ink)
                .accessibilityAddTraits(.isHeader)

            if report.promises.isEmpty {
                note("아침에 약속을 고르면, 지켰는지 여기서 보여 드려요")
            } else {
                ForEach(report.promises) { card($0) }
                if isLocked {
                    Button { showPaywall = true } label: {
                        Label("통한 약속 보기", systemImage: "lock.open")
                            .font(.headline)
                            .foregroundStyle(Color.onEmber)
                            .frame(maxWidth: .infinity, minHeight: 34)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .tint(.ember)
                } else if !storeManager.isPro {
                    note("내 기록의 약속 결과는 Pro에서 볼 수 있어요")
                }
            }
        }
    }

    private func card(_ promise: NightReport.Promise) -> some View {
        let isBest = !isLocked && promise.isTelling && promise == report.promises.first && promise.rate > 0.5
        return VStack(alignment: .leading, spacing: 10) {
            Text(promise.text)
                .font(.system(.body, design: .serif).weight(.medium))
                .foregroundStyle(Color.ink)
            if isLocked {
                Image(systemName: "lock.fill").foregroundStyle(Color.inkMuted.opacity(0.6)).accessibilityHidden(true)
            } else {
                if promise.tried > 0 {
                    HStack(spacing: 6) {
                        ForEach(0..<min(promise.tried, 12), id: \.self) { i in
                            let kept = Double(i) < (Double(promise.kept) / Double(promise.tried) * Double(min(promise.tried, 12))).rounded()
                            RoundedRectangle(cornerRadius: 3)
                                .fill(kept ? Color.ember : .clear)
                                .strokeBorder(kept ? Color.ember : Color.ink.opacity(0.35), lineWidth: 1.5)
                                .frame(width: 18, height: 18)
                        }
                    }
                    .accessibilityHidden(true)
                }
                Text(promise.isTelling
                     ? String(localized: "\(promise.tried)번 중 \(promise.kept)번 지켰어요")
                     : String(localized: "아직 \(promise.tried)번 해 봤어요. 조금 더 모아 볼게요"))
                    .font(.system(.body, design: .serif))
                    .foregroundStyle(isBest ? Color.ember : Color.inkMuted)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 14).fill(isBest ? Color.ember.opacity(0.12) : Color.ink.opacity(0.05)))
        .accessibilityElement(children: .combine)
    }

    private func note(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(.system(.body, design: .serif))
            .foregroundStyle(Color.inkMuted)
            .fixedSize(horizontal: false, vertical: true)
    }
}
