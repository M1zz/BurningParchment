// ReflectionUrnView.swift
// 사용자가 직접 만드는 여러 항아리. 한 항아리 안에 4종 카테고리의 재 입자가 섞여 쌓임.

import SwiftUI

// MARK: - Urn Shape

struct UrnShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let w = rect.width
        let h = rect.height
        let neckW = w * 0.42
        let neckH = h * 0.12
        let lipW  = w * 0.55
        let lipH  = h * 0.06
        let bodyTopY = neckH + lipH
        let bodyMidY = h * 0.55
        let baseW = w * 0.50
        let baseY = h - h * 0.04

        p.move(to: CGPoint(x: (w - lipW) / 2, y: 0))
        p.addLine(to: CGPoint(x: (w + lipW) / 2, y: 0))
        p.addLine(to: CGPoint(x: (w + lipW) / 2, y: lipH))
        p.addLine(to: CGPoint(x: (w + neckW) / 2, y: bodyTopY))
        p.addCurve(
            to: CGPoint(x: (w + baseW) / 2, y: baseY),
            control1: CGPoint(x: w * 1.05, y: bodyTopY + (bodyMidY - bodyTopY) * 0.4),
            control2: CGPoint(x: w * 0.95, y: bodyMidY + (baseY - bodyMidY) * 0.7)
        )
        p.addLine(to: CGPoint(x: (w + baseW) / 2, y: h))
        p.addLine(to: CGPoint(x: (w - baseW) / 2, y: h))
        p.addLine(to: CGPoint(x: (w - baseW) / 2, y: baseY))
        p.addCurve(
            to: CGPoint(x: (w - neckW) / 2, y: bodyTopY),
            control1: CGPoint(x: w * 0.05, y: bodyMidY + (baseY - bodyMidY) * 0.7),
            control2: CGPoint(x: -w * 0.05, y: bodyTopY + (bodyMidY - bodyTopY) * 0.4)
        )
        p.addLine(to: CGPoint(x: (w - lipW) / 2, y: lipH))
        p.closeSubpath()
        return p
    }
}

struct UrnInteriorShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let w = rect.width
        let h = rect.height
        let lipH  = h * 0.06
        let neckH = h * 0.12
        let bodyTopY = neckH + lipH
        let bodyMidY = h * 0.55
        let baseW = w * 0.46
        let baseY = h - h * 0.06
        let neckInsetW = w * 0.34

        p.move(to: CGPoint(x: (w - neckInsetW) / 2, y: bodyTopY))
        p.addLine(to: CGPoint(x: (w + neckInsetW) / 2, y: bodyTopY))
        p.addCurve(
            to: CGPoint(x: (w + baseW) / 2, y: baseY),
            control1: CGPoint(x: w * 0.98, y: bodyMidY * 0.95),
            control2: CGPoint(x: w * 0.90, y: bodyMidY * 1.4)
        )
        p.addLine(to: CGPoint(x: (w - baseW) / 2, y: baseY))
        p.addCurve(
            to: CGPoint(x: (w - neckInsetW) / 2, y: bodyTopY),
            control1: CGPoint(x: w * 0.10, y: bodyMidY * 1.4),
            control2: CGPoint(x: w * 0.02, y: bodyMidY * 0.95)
        )
        p.closeSubpath()
        return p
    }
}

// MARK: - Urn Engraving Shape
// 채움 비율에 따라 단계적으로 드러나는 선각 문양.
// 각 단계는 이전 단계를 포함 — 항아리를 "완성해가는" 느낌.

struct UrnEngravingShape: Shape {
    let fillLevel: Double

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let w = rect.width
        let h = rect.height

        // 단계 1 (≥ 5%): 하단부 가로선 한 줄 — 가장 먼저 드러남
        if fillLevel >= 0.05 {
            let y = h * 0.72
            p.move(to: CGPoint(x: w * 0.22, y: y))
            p.addLine(to: CGPoint(x: w * 0.78, y: y))
        }

        // 단계 2 (≥ 30%): 가로선 + 작은 마름모 3개
        if fillLevel >= 0.30 {
            let y = h * 0.62
            p.move(to: CGPoint(x: w * 0.24, y: y))
            p.addLine(to: CGPoint(x: w * 0.76, y: y))

            let diaY = h * 0.67
            for cx in [w * 0.32, w * 0.50, w * 0.68] {
                let s: CGFloat = 3.5
                p.move(to: CGPoint(x: cx, y: diaY - s))
                p.addLine(to: CGPoint(x: cx + s, y: diaY))
                p.addLine(to: CGPoint(x: cx, y: diaY + s))
                p.addLine(to: CGPoint(x: cx - s, y: diaY))
                p.closeSubpath()
            }
        }

        // 단계 3 (≥ 55%): 식물 덩굴 같은 곡선 (몸체 중간)
        if fillLevel >= 0.55 {
            // 왼쪽 덩굴
            p.move(to: CGPoint(x: w * 0.24, y: h * 0.50))
            p.addQuadCurve(
                to: CGPoint(x: w * 0.48, y: h * 0.44),
                control: CGPoint(x: w * 0.30, y: h * 0.42)
            )
            // 작은 잎
            p.move(to: CGPoint(x: w * 0.36, y: h * 0.45))
            p.addQuadCurve(
                to: CGPoint(x: w * 0.40, y: h * 0.40),
                control: CGPoint(x: w * 0.34, y: h * 0.40)
            )
            // 오른쪽 덩굴
            p.move(to: CGPoint(x: w * 0.76, y: h * 0.50))
            p.addQuadCurve(
                to: CGPoint(x: w * 0.52, y: h * 0.44),
                control: CGPoint(x: w * 0.70, y: h * 0.42)
            )
            // 작은 잎
            p.move(to: CGPoint(x: w * 0.64, y: h * 0.45))
            p.addQuadCurve(
                to: CGPoint(x: w * 0.60, y: h * 0.40),
                control: CGPoint(x: w * 0.66, y: h * 0.40)
            )
        }

        // 단계 4 (≥ 85%): 어깨/입구 띠 — 항아리 전체를 감싸는 마감 문양
        if fillLevel >= 0.85 {
            // 어깨 띠 (목 아래)
            let topY = h * 0.32
            p.move(to: CGPoint(x: w * 0.26, y: topY))
            p.addLine(to: CGPoint(x: w * 0.74, y: topY))
            // 작은 점 장식
            for cx in [w * 0.30, w * 0.50, w * 0.70] {
                p.addEllipse(in: CGRect(x: cx - 1.5, y: topY + 4, width: 3, height: 3))
            }
            // 바닥 마감선
            let baseY = h * 0.82
            p.move(to: CGPoint(x: w * 0.28, y: baseY))
            p.addLine(to: CGPoint(x: w * 0.72, y: baseY))
        }

        return p
    }
}

// MARK: - Seeded RNG

struct SeededRNG: RandomNumberGenerator {
    var state: UInt64
    init(seed: UInt64) { self.state = seed == 0 ? 0xDEADBEEF : seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

// MARK: - Mixed-Ash Urn Visual

/// 4색 입자가 섞여 쌓이는 항아리.  카테고리별 개수에 비례해 입자 수가 결정됨.
struct MixedAshUrnVisual: View {
    /// 입자 배치를 고정하는 시드. 항아리 id 든 달 문자열이든 같은 값이면 같은 그림이 나온다.
    let seed: String
    let fillLevel: Double
    let counts: [ReflectionCategory: Int]

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            ZStack {
                // 항아리 본체
                UrnShape()
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.32, green: 0.22, blue: 0.16),
                                Color(red: 0.20, green: 0.14, blue: 0.10),
                                Color(red: 0.14, green: 0.10, blue: 0.07)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(UrnShape().stroke(Color.orange.opacity(0.3), lineWidth: 1))
                    .shadow(color: .orange.opacity(0.15), radius: 12)

                // 재 (안쪽 클립)
                ashLayer(in: size)
                    .clipShape(UrnInteriorShape())

                // 선각 문양 — 채울수록 진해지고 확장됨, 항아리 본체 위에만 보이게 클립
                UrnEngravingShape(fillLevel: fillLevel)
                    .stroke(
                        Color(red: 0.98, green: 0.72, blue: 0.32)
                            .opacity(0.20 + 0.55 * min(fillLevel, 1.0)),
                        style: StrokeStyle(lineWidth: 0.9, lineCap: .round, lineJoin: .round)
                    )
                    .shadow(
                        color: Color.orange.opacity(fillLevel >= 0.85 ? 0.45 : 0.0),
                        radius: fillLevel >= 0.85 ? 3 : 0
                    )
                    .clipShape(UrnShape())
                    .allowsHitTesting(false)

                // 입구 빛
                UrnShape()
                    .stroke(Color.orange.opacity(0.55), lineWidth: 0.8)
                    .blur(radius: 0.5)
                    .mask(
                        Rectangle()
                            .frame(width: size.width, height: size.height * 0.08)
                            .offset(y: -size.height * 0.46)
                    )
            }
        }
    }

    @ViewBuilder
    private func ashLayer(in size: CGSize) -> some View {
        let interiorTop: CGFloat = size.height * 0.18
        let interiorBottom: CGFloat = size.height * 0.94
        let interiorHeight = interiorBottom - interiorTop
        // 담은 재가 하나도 없으면 바닥 한 줄도 그리지 않는다 — 빈 항아리는 정말 비어 보여야 한다.
        let hasAsh = counts.values.reduce(0, +) > 0
        let ashTopY = hasAsh
            ? interiorBottom - interiorHeight * CGFloat(max(0.04, fillLevel))
            : interiorBottom

        ZStack {
            // 빈 안쪽
            Rectangle().fill(Color.black.opacity(0.55))

            // 재 베이스 (어두운 회갈색 — 입자들이 그 위에 올라감)
            if hasAsh {
                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.30, green: 0.22, blue: 0.16),
                                Color(red: 0.18, green: 0.12, blue: 0.08)
                            ],
                            startPoint: .top, endPoint: .bottom
                        )
                    )
                    .frame(height: interiorBottom - ashTopY)
                    .offset(y: (ashTopY + interiorBottom) / 2 - size.height / 2)
            }

            // 4색 입자 — 카테고리별 개수에 비례 (바닥에 쌓임)
            Canvas { ctx, cSize in
                let baseSeed = UInt64(truncatingIfNeeded: seed.hashValue)
                var rng = SeededRNG(seed: baseSeed == 0 ? 0xDEADBEEF : baseSeed)

                let settledOrder: [ReflectionCategory] = [.forged, .accept, .missed, .stop, .uncategorized]
                for cat in settledOrder {
                    let count = counts[cat] ?? 0
                    guard count > 0 else { continue }
                    let particles = min(count * 4, 60)
                    let rgb = cat.particleColor
                    for _ in 0..<particles {
                        let x = CGFloat.random(in: 0...cSize.width, using: &rng)
                        let yRel = CGFloat.random(in: 0...1, using: &rng)
                        let y = ashTopY + (interiorBottom - ashTopY) * yRel
                        let r = CGFloat.random(in: 0.7...1.8, using: &rng)
                        let alpha = Double.random(in: 0.45...0.95, using: &rng)
                        ctx.fill(
                            Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                            with: .color(Color(red: rgb.0, green: rgb.1, blue: rgb.2).opacity(alpha))
                        )
                    }
                }

                // scattered — 회색 먼지.  쌓이지 않고 항아리 상단 빈 공간에 가볍게 떠다님.
                let scatteredCount = counts[.scattered] ?? 0
                if scatteredCount > 0 {
                    let dust = min(scatteredCount * 3, 40)
                    let rgb = ReflectionCategory.scattered.particleColor
                    // 떠다니는 영역: 입구 근처(interiorTop) ~ ashTopY 사이 + 약간 위로 겹침
                    let dustTop = interiorTop + 4
                    let dustBottom = max(dustTop + 8, ashTopY - 2)
                    for _ in 0..<dust {
                        let x = CGFloat.random(in: 0...cSize.width, using: &rng)
                        let yRel = CGFloat.random(in: 0...1, using: &rng)
                        // 위쪽일수록 밀도가 약간 낮아지게
                        let y = dustTop + (dustBottom - dustTop) * yRel
                        let r = CGFloat.random(in: 0.5...1.2, using: &rng)
                        let alpha = Double.random(in: 0.18...0.40, using: &rng)
                        ctx.fill(
                            Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                            with: .color(Color(red: rgb.0, green: rgb.1, blue: rgb.2).opacity(alpha))
                        )
                    }
                }
            }
            .frame(width: size.width, height: size.height)
            .allowsHitTesting(false)
        }
    }
}

// MARK: - Header Mini Button

struct AshUrnButton: View {
    @EnvironmentObject var reflectionManager: ReflectionManager
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack(alignment: .topTrailing) {
                if let urn = reflectionManager.urns.first {
                    MixedAshUrnVisual(
                        seed: urn.id.uuidString,
                        fillLevel: reflectionManager.fillLevel(for: urn),
                        counts: reflectionManager.categoryCounts(for: urn)
                    )
                    .frame(width: 22, height: 24)
                } else {
                    Image(systemName: "archivebox")
                        .font(.system(size: 17))
                        .foregroundColor(.orange.opacity(0.5))
                        .frame(width: 22, height: 24)
                }

                if reflectionManager.urns.count > 1 {
                    Text("\(reflectionManager.urns.count)")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background(Capsule().fill(Color.orange))
                        .offset(x: 6, y: -2)
                }
            }
        }
        .accessibilityLabel("재 항아리")
        .accessibilityValue("항아리 \(reflectionManager.urns.count)개, 회고 \(reflectionManager.totalReflectionCount)개")
        .accessibilityHint("탭하여 항아리 관리")
    }
}

// MARK: - Main View

struct ReflectionUrnView: View {
    @EnvironmentObject var reflectionManager: ReflectionManager
    @EnvironmentObject var storeManager: StoreManager
    @Environment(\.dismiss) private var dismiss

    var autoOpenInput: Bool = false

    @State private var showInput = false
    @State private var showPaywall = false
    @State private var scope: AshScope? = nil
    @State private var editing: DayReflection? = nil
    @State private var showAddUrn = false
    @State private var autoOpenTriggered = false
    /// 기록 공백 회수로 연 입력. 시트에 값을 직접 실어 보내야 첫 렌더에서 날짜가 제대로 잡힌다.
    @State private var sweepInput: SweepRange? = nil
    /// 시트가 닫힌 뒤 정리 여부를 판단하려고 들고 있는 같은 구간 (onDismiss 시점엔 위 값이 이미 비어 있다).
    @State private var pendingSweep: SweepRange? = nil


    var body: some View {
        ZStack {
            Color(red: 0.08, green: 0.06, blue: 0.04).ignoresSafeArea()

            if reflectionManager.urns.isEmpty {
                emptyState
            } else {
                ScrollView {
                    VStack(spacing: 18) {
                        sweepPrompt
                        urnShelf
                    }
                    .padding(.top, 10)
                    .padding(.bottom, 100)
                }
            }

            floatingActions
        }
        .navigationTitle("재 항아리")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                HStack(spacing: 16) {
                    NavigationLink {
                        AshInsightsView()
                            .environmentObject(reflectionManager)
                            .environmentObject(storeManager)
                    } label: {
                        Image(systemName: "chart.dots.scatter")
                            .font(.system(size: 17))
                            .foregroundColor(.orange)
                    }
                    .accessibilityLabel("재의 흐름 보기")

                    NavigationLink {
                        ReflectionBookView()
                            .environmentObject(reflectionManager)
                            .environmentObject(storeManager)
                    } label: {
                        Image(systemName: "book.closed.fill")
                            .font(.system(size: 17))
                            .foregroundColor(.orange)
                    }
                    .accessibilityLabel("회고 책으로 보기")

                    Button {
                        if storeManager.canAddUrn(currentCount: reflectionManager.urns.count) {
                            showAddUrn = true
                        } else {
                            showPaywall = true
                        }
                    } label: {
                        ZStack(alignment: .topTrailing) {
                            Image(systemName: "archivebox.fill")
                                .font(.system(size: 17))
                                .foregroundColor(.orange)
                            Image(systemName: "plus.circle.fill")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(.orange)
                                .background(Circle().fill(Color(red: 0.08, green: 0.06, blue: 0.04)))
                                .offset(x: 4, y: -4)
                        }
                    }
                    .accessibilityLabel("새 항아리 만들기")
                }
            }
        }
        .sheet(isPresented: $showInput) {
            ReflectionInputView(existing: nil)
                .environmentObject(reflectionManager)
                .environmentObject(storeManager)
        }
        .sheet(item: $sweepInput, onDismiss: finishSweepIfCollected) { range in
            ReflectionInputView(existing: nil, initialDate: range.end)
                .environmentObject(reflectionManager)
                .environmentObject(storeManager)
        }
        .sheet(item: $editing) { item in
            ReflectionInputView(existing: item)
                .environmentObject(reflectionManager)
                .environmentObject(storeManager)
        }
        .sheet(isPresented: $showPaywall) {
            PaywallView()
                .environmentObject(storeManager)
        }
        .sheet(item: $scope) { s in
            AshDetailView(scope: s) { ref in editing = ref }
                .environmentObject(reflectionManager)
                .environmentObject(storeManager)
        }
        .sheet(isPresented: $showAddUrn) {
            UrnEditView(editing: nil)
                .environmentObject(reflectionManager)
        }
        .onAppear {
            guard autoOpenInput, !autoOpenTriggered, !reflectionManager.urns.isEmpty else { return }
            autoOpenTriggered = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                showInput = true
            }
        }
    }

    // MARK: - Empty

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "archivebox")
                .font(.system(size: 56))
                .foregroundColor(.orange.opacity(0.25))
            Text("아직 항아리가 없어요")
                .font(.system(size: 17, weight: .medium, design: .serif))
                .foregroundColor(.gray.opacity(0.55))
            Text("첫 항아리부터 만들어보세요.\n주제나 영역으로 이름을 지으면 좋아요.")
                .font(.system(size: 12))
                .foregroundColor(.gray.opacity(0.4))
                .multilineTextAlignment(.center)

            Button {
                showAddUrn = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus")
                    Text("첫 항아리 만들기")
                }
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(.orange)
                .padding(.vertical, 10)
                .padding(.horizontal, 18)
                .background(
                    Capsule().fill(Color.orange.opacity(0.15))
                        .overlay(Capsule().stroke(Color.orange.opacity(0.35), lineWidth: 1))
                )
            }
            .padding(.top, 8)
        }
    }

    // MARK: - Shelf (항아리 선반)
    // 항아리 자체가 달이다. 한 해가 선반 한 벌 — 1월부터 12월까지 12개가 기본으로 놓인다.
    // 그 위에 사용자가 직접 만든 항아리들이 자기 칸(내 항아리)에 따로 올라간다.
    // 달 항아리는 날짜에서 저절로 생기는 것이고, 내 항아리는 직접 골라 담는 그릇이다.

    /// 널판 한 칸에 놓이는 자리 수.
    private static let slotsPerBoard = 4
    private static let jarSize = CGSize(width: 64, height: 72)

    private enum ShelfItem: Identifiable {
        case urn(Urn)
        case month(Date)
        case addSlot

        var id: String {
            switch self {
            case .urn(let u):    return "urn-\(u.id.uuidString)"
            case .month(let m):  return "month-\(m.timeIntervalSinceReferenceDate)"
            case .addSlot:       return "add-slot"
            }
        }
    }

    /// 기록 공백 구간.
    struct SweepRange: Identifiable {
        let start: Date
        let end: Date
        var id: String {
            "\(start.timeIntervalSinceReferenceDate)-\(end.timeIntervalSinceReferenceDate)"
        }
    }

    /// 항아리 상세에서 볼 범위.
    enum AshScope: Identifiable {
        case urn(Urn)
        case month(Date)

        var id: String {
            switch self {
            case .urn(let u):   return "urn-\(u.id.uuidString)"
            case .month(let m): return "month-\(m.timeIntervalSinceReferenceDate)"
            }
        }
    }

    private var calendar: Calendar { Calendar.current }

    private var urnShelf: some View {
        VStack(spacing: 20) {
            shelfUnit {
                myUrnBoards
            }
            ForEach(reflectionManager.ashYears, id: \.self) { year in
                shelfUnit {
                    yearBoards(year)
                }
            }
        }
        .padding(.horizontal, 16)
    }

    /// 뒷판 + 양옆 기둥으로 감싼 선반 한 벌.
    private func shelfUnit<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: 0) {
            shelfPost
            VStack(spacing: 0) { content() }
            shelfPost
        }
        .background(shelfBackWall)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color(red: 0.30, green: 0.20, blue: 0.12), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.55), radius: 16, y: 8)
    }

    /// 선반 뒷판 — 위가 어둡고 아래로 갈수록 옅어져 안쪽 깊이가 생긴다.
    private var shelfBackWall: some View {
        LinearGradient(
            colors: [
                Color(red: 0.13, green: 0.09, blue: 0.06),
                Color(red: 0.09, green: 0.06, blue: 0.04)
            ],
            startPoint: .top, endPoint: .bottom
        )
    }

    /// 양옆 기둥.
    private var shelfPost: some View {
        LinearGradient(
            colors: [
                Color(red: 0.40, green: 0.27, blue: 0.17),
                Color(red: 0.24, green: 0.16, blue: 0.10),
                Color(red: 0.31, green: 0.21, blue: 0.13)
            ],
            startPoint: .leading, endPoint: .trailing
        )
        .frame(width: 9)
    }

    // MARK: 내 항아리 칸

    @ViewBuilder
    private var myUrnBoards: some View {
        let items = reflectionManager.urns.map { ShelfItem.urn($0) } + [.addSlot]
        let boards = stride(from: 0, to: items.count, by: Self.slotsPerBoard).map {
            Array(items[$0 ..< min($0 + Self.slotsPerBoard, items.count)])
        }
        ForEach(Array(boards.enumerated()), id: \.offset) { idx, board in
            VStack(spacing: 0) {
                compartment(board)
                plank(
                    title: idx == 0 ? String(localized: "내 항아리") : "",
                    trailing: idx == 0
                        ? String(localized: "항아리 \(reflectionManager.urns.count)개")
                        : "",
                    highlighted: true,
                    locked: false
                )
            }
        }
    }

    // MARK: 한 해 = 선반 한 벌, 1월~12월

    private func yearBoards(_ year: Int) -> some View {
        let months = reflectionManager.months(ofYear: year)
        let boards = stride(from: 0, to: months.count, by: Self.slotsPerBoard).map {
            Array(months[$0 ..< min($0 + Self.slotsPerBoard, months.count)])
        }
        return ForEach(Array(boards.enumerated()), id: \.offset) { idx, board in
            VStack(spacing: 0) {
                compartment(board.map { ShelfItem.month($0) })
                plank(
                    title: boardTitle(year: year, months: board),
                    trailing: String(localized: "재 \(boardAshCount(board))개"),
                    highlighted: board.contains(where: { isCurrentMonth($0) }),
                    locked: board.allSatisfy { isMonthLocked($0) }
                )
            }
        }
    }

    private func boardTitle(year: Int, months: [Date]) -> String {
        guard let first = months.first, let last = months.last else { return String(year) }
        let yearFormat = DateFormatter()
        yearFormat.locale = Locale.current
        yearFormat.setLocalizedDateFormatFromTemplate("y")
        let monthFormat = DateFormatter()
        monthFormat.locale = Locale.current
        monthFormat.setLocalizedDateFormatFromTemplate("MMM")
        return "\(yearFormat.string(from: first)) · \(monthFormat.string(from: first)) – \(monthFormat.string(from: last))"
    }

    private func boardAshCount(_ months: [Date]) -> Int {
        months.reduce(0) { $0 + reflectionManager.reflections(inMonth: $1).count }
    }

    private func isCurrentMonth(_ month: Date) -> Bool {
        calendar.isDate(month, equalTo: Date(), toGranularity: .month)
    }

    private func isFutureMonth(_ month: Date) -> Bool {
        guard let start = calendar.dateInterval(of: .month, for: Date())?.start else { return false }
        return month > start
    }

    /// 그달의 마지막 날조차 잠겼으면 잠긴 달이다.
    private func isMonthLocked(_ month: Date) -> Bool {
        guard let interval = calendar.dateInterval(of: .month, for: month),
              let lastDay = calendar.date(byAdding: .day, value: -1, to: interval.end)
        else { return false }
        return !storeManager.canViewHistory(on: calendar.startOfDay(for: lastDay))
    }

    // MARK: 널판과 칸

    /// 널판 위 공간 — 항아리들이 놓이는 칸. 자리가 남으면 빈 채로 둔다.
    private func compartment(_ items: [ShelfItem]) -> some View {
        HStack(alignment: .bottom, spacing: 0) {
            ForEach(items) { item in
                shelfSlot(item)
            }
            if items.count < Self.slotsPerBoard {
                ForEach(0 ..< (Self.slotsPerBoard - items.count), id: \.self) { _ in
                    Color.clear.frame(maxWidth: .infinity)
                }
            }
        }
        .frame(height: Self.jarSize.height + 36, alignment: .bottom)
        .padding(.horizontal, 6)
    }

    /// 널판 — 얇은 윗면 + 두꺼운 앞면. 앞면에 그 칸의 이름이 새겨진다.
    private func plank(title: String, trailing: String, highlighted: Bool, locked: Bool) -> some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.52, green: 0.36, blue: 0.22),
                            Color(red: 0.38, green: 0.26, blue: 0.16)
                        ],
                        startPoint: .top, endPoint: .bottom
                    )
                )
                .frame(height: 4)

            ZStack {
                LinearGradient(
                    colors: [
                        Color(red: 0.30, green: 0.20, blue: 0.12),
                        Color(red: 0.17, green: 0.11, blue: 0.07)
                    ],
                    startPoint: .top, endPoint: .bottom
                )

                HStack(spacing: 6) {
                    if locked {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 9))
                    }
                    Text(title)
                        .font(.system(size: 11, weight: .semibold, design: .serif))
                    Spacer()
                    Text(trailing)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(Color(red: 0.60, green: 0.44, blue: 0.26))
                }
                .foregroundColor(highlighted
                    ? Color(red: 0.95, green: 0.72, blue: 0.40)
                    : Color(red: 0.78, green: 0.58, blue: 0.34))
                .shadow(color: .black.opacity(0.8), radius: 0.5, y: 0.5)
                .padding(.horizontal, 12)
            }
            .frame(height: 24)
        }
        .shadow(color: .black.opacity(0.6), radius: 5, y: 4)
    }

    // MARK: 칸 안의 자리

    @ViewBuilder
    private func shelfSlot(_ item: ShelfItem) -> some View {
        switch item {
        case .urn(let urn):    urnSlot(urn)
        case .month(let m):    monthSlot(m)
        case .addSlot:         addSlot
        }
    }

    /// 항아리 하나가 널판에 놓인 모습 — 접지 그림자 + 그 아래 이름표.
    private func jarOnBoard(seed: String,
                            fillLevel: Double,
                            counts: [ReflectionCategory: Int],
                            locked: Bool = false,
                            label: some View) -> some View {
        VStack(spacing: 5) {
            ZStack(alignment: .bottom) {
                Ellipse()
                    .fill(
                        RadialGradient(
                            colors: [Color.black.opacity(0.65), Color.black.opacity(0.0)],
                            center: .center, startRadius: 0, endRadius: Self.jarSize.width * 0.34
                        )
                    )
                    .frame(width: Self.jarSize.width * 0.94, height: 13)
                    .offset(y: 3)
                    .blur(radius: 2)

                MixedAshUrnVisual(seed: seed, fillLevel: fillLevel, counts: counts)
                    .frame(width: Self.jarSize.width, height: Self.jarSize.height)
            }
            // 잠긴 달도 어느 달인지는 읽을 수 있어야 한다 — 베일은 항아리에만 씌운다.
            .modifier(AshLockVeil(active: locked))

            label
                .opacity(locked ? 0.5 : 1)
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
    }

    /// 달 항아리 — 그달에 담긴 모든 재가 들어 있다.
    @ViewBuilder
    private func monthSlot(_ month: Date) -> some View {
        let count = reflectionManager.reflections(inMonth: month).count
        let locked = isMonthLocked(month)
        let future = isFutureMonth(month)

        let jar = jarOnBoard(
            seed: "month-\(month.timeIntervalSinceReferenceDate)",
            fillLevel: reflectionManager.fillLevel(ofMonth: month),
            counts: reflectionManager.categoryCounts(ofMonth: month),
            locked: locked,
            label: HStack(spacing: 3) {
                Text(monthLabel(month))
                    .font(.system(size: 10, weight: isCurrentMonth(month) ? .bold : .regular, design: .serif))
                if count > 0 {
                    Text("\(count)")
                        .font(.system(size: 9, design: .monospaced))
                        .foregroundColor(.gray.opacity(0.45))
                }
            }
            .foregroundColor(isCurrentMonth(month) ? .orange.opacity(0.95) : .orange.opacity(0.6))
        )

        if locked {
            jar
                .onTapGesture { showPaywall = true }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(monthLabel(month)), 잠김")
                .accessibilityHint("프로로 잠금을 풀면 1년보다 오래된 회고도 볼 수 있어요")
        } else if future {
            // 아직 오지 않은 달 — 자리만 비워 둔다.
            jar.opacity(0.28)
        } else {
            jar
                .onTapGesture { scope = .month(month) }
                .dropDestination(for: String.self) { ids, _ in
                    // 달 항아리로 끌어다 놓으면 그 회고의 날짜를 그 달로 옮긴다.
                    moveReflections(ids, toMonth: month)
                } isTargeted: { _ in }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(monthLabel(month))
                .accessibilityValue("재 \(count)개")
        }
    }

    private func monthLabel(_ month: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale.current
        f.setLocalizedDateFormatFromTemplate("MMM")
        return f.string(from: month)
    }

    /// 내가 만든 항아리 — 통산으로 담긴 재를 보여준다.
    private func urnSlot(_ urn: Urn) -> some View {
        let count = reflectionManager.reflections(in: urn).count
        return jarOnBoard(
            seed: urn.id.uuidString,
            fillLevel: reflectionManager.fillLevel(for: urn),
            counts: reflectionManager.categoryCounts(for: urn),
            label: HStack(spacing: 3) {
                Text(urn.emoji)
                    .font(.system(size: 9))
                Text(urn.name)
                    .font(.system(size: 10, design: .serif))
                    .lineLimit(1)
                Text("\(count)")
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundColor(.gray.opacity(0.45))
            }
            .foregroundColor(.orange.opacity(0.7))
        )
        .onTapGesture { scope = .urn(urn) }
        .dropDestination(for: String.self) { ids, _ in
            moveReflections(ids, toUrn: urn)
        } isTargeted: { _ in }
        .contextMenu {
            Button {
                scope = .urn(urn)
            } label: {
                Label("열기", systemImage: "arrow.up.right.square")
            }
            Button(role: .destructive) {
                reflectionManager.deleteUrn(id: urn.id)
            } label: {
                Label("항아리 삭제", systemImage: "trash")
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(urn.name) 항아리")
        .accessibilityValue("재 \(count)개")
    }

    /// 내 항아리 칸 끝의 빈 자리.
    private var addSlot: some View {
        VStack(spacing: 5) {
            ZStack {
                UrnShape()
                    .stroke(
                        Color.orange.opacity(0.22),
                        style: StrokeStyle(lineWidth: 1, dash: [4, 4])
                    )
                    .frame(width: Self.jarSize.width, height: Self.jarSize.height)
                Image(systemName: "plus")
                    .font(.system(size: 16, weight: .light))
                    .foregroundColor(.orange.opacity(0.35))
            }

            Text("빈 자리")
                .font(.system(size: 10, design: .serif))
                .foregroundColor(.gray.opacity(0.4))
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .onTapGesture {
            if storeManager.canAddUrn(currentCount: reflectionManager.urns.count) {
                showAddUrn = true
            } else {
                showPaywall = true
            }
        }
        .accessibilityLabel("빈 자리")
        .accessibilityHint("탭하여 새 항아리 올리기")
    }

    // MARK: 드래그로 옮기기

    private func moveReflections(_ ids: [String], toUrn urn: Urn) -> Bool {
        var moved = false
        for idStr in ids {
            guard let uuid = UUID(uuidString: idStr),
                  var ref = reflectionManager.reflections.first(where: { $0.id == uuid })
            else { continue }
            ref.urnId = urn.id
            reflectionManager.update(ref)
            moved = true
        }
        if moved { UINotificationFeedbackGenerator().notificationOccurred(.success) }
        return moved
    }

    /// 달 항아리로 옮기면 날짜만 그 달로 바뀐다 (같은 날짜 번호를 유지, 없으면 그달 마지막 날).
    private func moveReflections(_ ids: [String], toMonth month: Date) -> Bool {
        var moved = false
        for idStr in ids {
            guard let uuid = UUID(uuidString: idStr),
                  var ref = reflectionManager.reflections.first(where: { $0.id == uuid }),
                  let target = movedDate(ref.date, into: month)
            else { continue }
            ref.date = target
            reflectionManager.update(ref)
            moved = true
        }
        if moved { UINotificationFeedbackGenerator().notificationOccurred(.success) }
        return moved
    }

    private func movedDate(_ date: Date, into month: Date) -> Date? {
        guard let range = calendar.range(of: .day, in: .month, for: month) else { return nil }
        let day = min(calendar.component(.day, from: date), range.count)
        var comps = calendar.dateComponents([.year, .month], from: month)
        comps.day = day
        return calendar.date(from: comps).map { DayReflection.normalize($0) }
    }

    // MARK: - Unrecorded Gap (모아둔 재)
    // 앱을 며칠 안 연 사이의 시간은 아무 항아리에도 담기지 않는다.
    // 돌아왔을 때 그 구간을 한 번에 날려버리거나, 의미를 적어 담게 한다.

    @ViewBuilder
    private var sweepPrompt: some View {
        if let gap = reflectionManager.unrecordedAshGap {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    Image(systemName: "wind")
                        .font(.system(size: 12))
                    Text("모아둔 재")
                        .font(.system(size: 12, weight: .semibold))
                }
                .foregroundColor(.orange.opacity(0.75))

                Text(gapQuestion(gap.days))
                    .font(.system(size: 16, weight: .semibold, design: .serif))
                    .foregroundColor(.orange.opacity(0.92))
                    .fixedSize(horizontal: false, vertical: true)

                Text("\(rangeLabel(gap)) — 아직 어느 항아리에도 담기지 않은 시간이에요.")
                    .font(.system(size: 11))
                    .foregroundColor(.gray.opacity(0.5))
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 8) {
                    Button {
                        blowAwayGap(gap)
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "wind")
                            Text("날려버리기")
                        }
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.gray.opacity(0.75))
                        .padding(.vertical, 9)
                        .frame(maxWidth: .infinity)
                        .background(
                            Capsule().fill(Color.white.opacity(0.05))
                                .overlay(Capsule().stroke(Color.gray.opacity(0.28), lineWidth: 1))
                        )
                    }

                    Button {
                        collectGap(gap)
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "square.and.pencil")
                            Text("의미 적어 담기")
                        }
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(Color(red: 0.10, green: 0.07, blue: 0.05))
                        .padding(.vertical, 9)
                        .frame(maxWidth: .infinity)
                        .background(Capsule().fill(Color.orange.opacity(0.9)))
                    }
                }
                .padding(.top, 2)
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(Color.white.opacity(0.035))
                    .overlay(RoundedRectangle(cornerRadius: 14)
                        .stroke(Color.orange.opacity(0.20), lineWidth: 1))
            )
            .padding(.horizontal, 16)
            .transition(.opacity.combined(with: .move(edge: .top)))
        }
    }

    /// 2주 이상은 주 단위로, 그보다 짧으면 일 단위로 묻는다.
    private func gapQuestion(_ days: Int) -> String {
        days >= 14
            ? String(localized: "지난 \(days / 7)주간의 재를 어떻게 할까요?")
            : String(localized: "지난 \(days)일간의 재를 어떻게 할까요?")
    }

    private func rangeLabel(_ gap: (start: Date, end: Date, days: Int)) -> String {
        let f = DateFormatter()
        f.locale = Locale.current
        f.setLocalizedDateFormatFromTemplate("Md")
        return "\(f.string(from: gap.start)) ~ \(f.string(from: gap.end))"
    }

    private func blowAwayGap(_ gap: (start: Date, end: Date, days: Int)) {
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        withAnimation(.easeOut(duration: 0.45)) {
            reflectionManager.sweepAsh(through: gap.end)
        }
    }

    private func collectGap(_ gap: (start: Date, end: Date, days: Int)) {
        let range = SweepRange(start: gap.start, end: gap.end)
        pendingSweep = range
        sweepInput = range
    }

    /// 공백 구간에 실제로 재가 담겼을 때만 그 구간을 정리 처리한다.
    /// 그냥 시트를 닫았다면 다음에 다시 물어본다.
    private func finishSweepIfCollected() {
        guard let range = pendingSweep else { return }
        pendingSweep = nil
        let collected = reflectionManager.reflections.contains {
            $0.date >= range.start && $0.date <= range.end
        }
        if collected {
            withAnimation(.easeOut(duration: 0.3)) {
                reflectionManager.sweepAsh(through: range.end)
            }
        }
    }

    // MARK: - Floating Action

    private var floatingActions: some View {
        VStack {
            Spacer()
            HStack {
                Spacer()
                if !reflectionManager.urns.isEmpty {
                    Button { showInput = true } label: {
                        Image(systemName: "square.and.pencil")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(width: 56, height: 56)
                            .background(
                                Circle()
                                    .fill(LinearGradient(
                                        colors: [Color.orange, Color(red: 0.85, green: 0.40, blue: 0.20)],
                                        startPoint: .topLeading, endPoint: .bottomTrailing
                                    ))
                            )
                            .shadow(color: .orange.opacity(0.35), radius: 14, y: 4)
                    }
                    .padding(.trailing, 22)
                    .padding(.bottom, 22)
                    .accessibilityLabel("새 회고 적기")
                }
            }
        }
    }
}

// MARK: - Ash Insights (재의 흐름)
// 항아리 선반과 분리된 화면. 분포 그래프와 잔불 달력만 모아서 보여준다.
// 선반은 "무엇을 담았나", 이 화면은 "어떻게 흘러왔나"를 맡는다.

struct AshInsightsView: View {
    @EnvironmentObject var reflectionManager: ReflectionManager
    @EnvironmentObject var storeManager: StoreManager

    @State private var editing: DayReflection? = nil

    var body: some View {
        ZStack {
            Color(red: 0.08, green: 0.06, blue: 0.04).ignoresSafeArea()

            if reflectionManager.reflections.isEmpty {
                emptyState
            } else {
                ScrollView {
                    VStack(spacing: 20) {
                        ReflectionDistributionView()
                        EmberCalendarView(onEdit: { editing = $0 })
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 40)
                }
            }
        }
        .navigationTitle("재의 흐름")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $editing) { item in
            ReflectionInputView(existing: item)
                .environmentObject(reflectionManager)
                .environmentObject(storeManager)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "chart.dots.scatter")
                .font(.system(size: 48))
                .foregroundColor(.orange.opacity(0.22))
            Text("아직 흘러간 재가 없어요")
                .font(.system(size: 16, weight: .medium, design: .serif))
                .foregroundColor(.gray.opacity(0.55))
            Text("회고를 몇 개 적으면\n분포와 잔불 달력이 여기에 나타나요.")
                .font(.system(size: 12))
                .foregroundColor(.gray.opacity(0.4))
                .multilineTextAlignment(.center)
        }
    }
}

// MARK: - History Lock (옛 재 잠금)
// 무료는 최근 1년치 재만 펼쳐 볼 수 있다. 그보다 오래된 재는 흐릿하게 가리고 자물쇠만 남긴다.
// 지우지는 않는다 — 항아리 개수·채움 높이·분포 통계에는 계속 반영되고, 프로를 사면 그대로 다시 보인다.

/// 잠긴 옛 재를 덮는 베일. 무엇인가 쌓여 있다는 것만 보이고 내용은 읽을 수 없다.
struct AshLockVeil: ViewModifier {
    var active: Bool = true

    func body(content: Content) -> some View {
        if active {
            content
                .blur(radius: 5)
                .opacity(0.45)
                .overlay(
                    Image(systemName: "lock.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.orange.opacity(0.9))
                        .shadow(color: .black.opacity(0.7), radius: 5)
                )
                .contentShape(Rectangle())
        } else {
            content
        }
    }
}

extension View {
    func ashLockVeil() -> some View {
        modifier(AshLockVeil())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("잠긴 옛 재")
            .accessibilityHint("프로로 잠금을 풀면 1년보다 오래된 회고도 볼 수 있어요")
    }
}

/// 잠긴 옛 재가 몇 개인지 알려주고 페이월로 보내는 띠.
struct LockedHistoryNotice: View {
    let count: Int
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 12))
                VStack(alignment: .leading, spacing: 2) {
                    Text("1년보다 오래된 재 \(count)개")
                        .font(.system(size: 12, weight: .semibold, design: .serif))
                    Text("프로로 잠금을 풀면 처음부터 다시 읽을 수 있어요")
                        .font(.system(size: 10))
                        .foregroundColor(.gray.opacity(0.55))
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
            }
            .foregroundColor(.orange.opacity(0.8))
            .padding(.vertical, 10)
            .padding(.horizontal, 12)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color.orange.opacity(0.07))
                    .overlay(RoundedRectangle(cornerRadius: 10)
                        .stroke(Color.orange.opacity(0.22), lineWidth: 1))
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Reflection Row

struct ReflectionRow: View {
    let item: DayReflection
    let urn: Urn?

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Circle()
                .fill(rowDotColor)
                .frame(width: 7, height: 7)
                .padding(.top, 7)

            VStack(alignment: .leading, spacing: 6) {
                Text(item.text)
                    .font(.system(size: 14, design: .serif))
                    .foregroundColor(.orange.opacity(0.88))
                    .lineLimit(nil)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 8) {
                    if let urn {
                        Text("\(urn.emoji) \(urn.name)")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(.orange.opacity(0.65))
                    }
                    if item.category != .uncategorized {
                        Text(item.category.shortLabel)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(rowDotColor)
                    }
                    Text(item.dateString)
                        .font(.system(size: 10))
                        .foregroundColor(.gray.opacity(0.45))
                    if let kw = item.keyword, !kw.isEmpty {
                        Text("#\(kw)")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(.orange.opacity(0.7))
                            .padding(.vertical, 2)
                            .padding(.horizontal, 6)
                            .background(Capsule().fill(Color.orange.opacity(0.10)))
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(Color.white.opacity(0.03))
        )
    }

    private var rowDotColor: Color {
        let c = item.category.particleColor
        return Color(red: c.0, green: c.1, blue: c.2)
    }
}

// MARK: - Ember Calendar (잔불 달력)
// 한 달 격자에 하루 = 잔불 하나.
// 회고가 있는 날은 그날의 대표 카테고리 색으로 빛나고, 없는 날은 꺼진 재.
// 날을 탭하면 그날의 회고가 아래에 펼쳐짐.

struct EmberCalendarView: View {
    @EnvironmentObject var reflectionManager: ReflectionManager
    @EnvironmentObject var storeManager: StoreManager
    let onEdit: (DayReflection) -> Void

    @State private var displayedMonth: Date
    @State private var selectedDay: Date?
    @State private var showPaywall = false

    init(onEdit: @escaping (DayReflection) -> Void) {
        self.onEdit = onEdit
        let cal = Calendar.current
        _displayedMonth = State(initialValue: cal.dateInterval(of: .month, for: Date())?.start ?? Date())
        _selectedDay = State(initialValue: cal.startOfDay(for: Date()))
    }

    private var cal: Calendar {
        var c = Calendar.current
        c.locale = Locale.current
        c.firstWeekday = 2  // 월요일 시작
        return c
    }

    private var weekdaySymbols: [String] {
        let symbols = cal.veryShortWeekdaySymbols
        let first = cal.firstWeekday - 1
        return Array(symbols[first...]) + Array(symbols[..<first])
    }

    private var byDay: [Date: [DayReflection]] {
        Dictionary(grouping: reflectionManager.reflections) { cal.startOfDay(for: $0.date) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            weekdayHeader
            dayGrid
            Divider()
                .background(Color.orange.opacity(0.12))
            selectedDayDetail
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color.white.opacity(0.03))
                .overlay(RoundedRectangle(cornerRadius: 14)
                    .stroke(Color.orange.opacity(0.10), lineWidth: 1))
        )
        .sheet(isPresented: $showPaywall) {
            PaywallView()
                .environmentObject(storeManager)
        }
    }

    // MARK: Header

    private var monthTitle: String {
        let f = DateFormatter()
        f.locale = Locale.current
        f.setLocalizedDateFormatFromTemplate("yMMMM")
        return f.string(from: displayedMonth)
    }

    private var canGoNext: Bool {
        guard let next = cal.date(byAdding: .month, value: 1, to: displayedMonth) else { return false }
        return next <= Date()
    }

    /// 무료는 열람 가능한 구간이 하루라도 걸친 달까지만 되돌아갈 수 있다.
    private var canGoPrev: Bool {
        guard let prev = cal.date(byAdding: .month, value: -1, to: displayedMonth),
              let end = cal.dateInterval(of: .month, for: prev)?.end else { return false }
        return storeManager.isPro || end > StoreManager.freeHistoryCutoff
    }

    private var header: some View {
        HStack {
            HStack(spacing: 6) {
                Image(systemName: "flame")
                    .font(.system(size: 11))
                    .foregroundColor(.orange.opacity(0.6))
                Text(monthTitle)
                    .font(.system(size: 14, weight: .semibold, design: .serif))
                    .foregroundColor(.orange.opacity(0.85))
            }

            Spacer()

            HStack(spacing: 4) {
                Button {
                    // 잠긴 구간이면 되돌아가는 대신 잠금 해제를 안내한다.
                    if canGoPrev { moveMonth(-1) } else { showPaywall = true }
                } label: {
                    Image(systemName: canGoPrev ? "chevron.left" : "lock.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(canGoPrev ? .orange.opacity(0.7) : .orange.opacity(0.4))
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(Color.white.opacity(0.04)))
                }
                .accessibilityLabel(canGoPrev
                    ? String(localized: "이전 달")
                    : String(localized: "잠긴 이전 달"))
                .accessibilityHint(canGoPrev
                    ? ""
                    : String(localized: "프로로 잠금을 풀면 1년보다 오래된 달도 볼 수 있어요"))

                Button { moveMonth(1) } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(canGoNext ? .orange.opacity(0.7) : .gray.opacity(0.25))
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(Color.white.opacity(0.04)))
                }
                .disabled(!canGoNext)
                .accessibilityLabel("다음 달")
            }
        }
    }

    private func moveMonth(_ delta: Int) {
        guard let next = cal.date(byAdding: .month, value: delta, to: displayedMonth) else { return }
        let gen = UISelectionFeedbackGenerator()
        gen.selectionChanged()
        withAnimation(.easeInOut(duration: 0.18)) {
            displayedMonth = next
            // 이동한 달에 오늘이 있으면 오늘을, 아니면 선택 해제
            if cal.isDate(next, equalTo: Date(), toGranularity: .month) {
                selectedDay = cal.startOfDay(for: Date())
            } else {
                selectedDay = nil
            }
        }
    }

    // MARK: Grid

    private var weekdayHeader: some View {
        HStack(spacing: 4) {
            ForEach(weekdaySymbols, id: \.self) { symbol in
                Text(symbol)
                    .font(.system(size: 10, design: .serif))
                    .foregroundColor(.gray.opacity(0.45))
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private var monthDays: [Date?] {
        guard let interval = cal.dateInterval(of: .month, for: displayedMonth),
              let dayCount = cal.range(of: .day, in: .month, for: displayedMonth)?.count
        else { return [] }
        let first = interval.start
        let leadingBlanks = (cal.component(.weekday, from: first) - cal.firstWeekday + 7) % 7
        var result: [Date?] = Array(repeating: nil, count: leadingBlanks)
        for d in 0..<dayCount {
            result.append(cal.date(byAdding: .day, value: d, to: first))
        }
        return result
    }

    private var dayGrid: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 4) {
            ForEach(Array(monthDays.enumerated()), id: \.offset) { _, day in
                if let day {
                    dayCell(day)
                } else {
                    Color.clear.frame(height: 40)
                }
            }
        }
    }

    private func dayCell(_ day: Date) -> some View {
        let items = byDay[cal.startOfDay(for: day)] ?? []
        let isToday = cal.isDateInToday(day)
        let isSelected = selectedDay.map { cal.isDate($0, inSameDayAs: day) } ?? false
        let isFuture = day > Date() && !isToday
        let isLocked = !storeManager.canViewHistory(on: cal.startOfDay(for: day))

        return Button {
            guard !isLocked else {
                showPaywall = true
                return
            }
            let gen = UISelectionFeedbackGenerator()
            gen.selectionChanged()
            withAnimation(.easeInOut(duration: 0.15)) {
                selectedDay = cal.startOfDay(for: day)
            }
        } label: {
            VStack(spacing: 4) {
                Text("\(cal.component(.day, from: day))")
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundColor(isToday
                        ? .orange.opacity(0.95)
                        : .gray.opacity(isFuture ? 0.2 : 0.5))

                ZStack {
                    if isLocked {
                        // 잠긴 옛 날 — 잔불 대신 자물쇠만
                        Image(systemName: "lock.fill")
                            .font(.system(size: 7))
                            .foregroundColor(.orange.opacity(items.isEmpty ? 0.18 : 0.45))
                    } else if items.isEmpty {
                        // 꺼진 재
                        Circle()
                            .fill(Color.white.opacity(isFuture ? 0.03 : 0.10))
                            .frame(width: 6, height: 6)
                    } else {
                        // 잔불 — 대표 카테고리 색으로 빛남, 개수만큼 커짐
                        let color = emberColor(for: items)
                        let size = emberSize(count: items.count)
                        Circle()
                            .fill(color)
                            .frame(width: size, height: size)
                            .shadow(color: color.opacity(0.9), radius: 3)
                            .shadow(color: .orange.opacity(0.5), radius: 6)
                    }
                }
                .frame(height: 12)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 40)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(isSelected ? Color.orange.opacity(0.10) : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(
                        isToday ? Color.orange.opacity(0.55)
                        : (isSelected ? Color.orange.opacity(0.30) : Color.clear),
                        lineWidth: 1
                    )
            )
        }
        .disabled(isFuture)
        .accessibilityLabel(isLocked
            ? String(localized: "잠긴 날")
            : dayAccessibilityLabel(day, count: items.count, isToday: isToday))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func emberColor(for items: [DayReflection]) -> Color {
        var counts: [ReflectionCategory: Int] = [:]
        for r in items { counts[r.category, default: 0] += 1 }
        let cat = counts.max { $0.value < $1.value }?.key ?? .uncategorized
        let c = cat.particleColor
        return Color(red: c.0, green: c.1, blue: c.2)
    }

    private func emberSize(count: Int) -> CGFloat {
        switch count {
        case 1:  return 7
        case 2:  return 9
        default: return 11
        }
    }

    private func dayAccessibilityLabel(_ day: Date, count: Int, isToday: Bool) -> String {
        let f = DateFormatter()
        f.locale = Locale.current
        f.setLocalizedDateFormatFromTemplate("Md")
        let base = (isToday ? String(localized: "오늘, ") : "") + f.string(from: day)
        return count > 0 ? String(localized: "\(base), 회고 \(count)개") : String(localized: "\(base), 기록 없음")
    }

    // MARK: Selected Day Detail

    @ViewBuilder
    private var selectedDayDetail: some View {
        if let sel = selectedDay {
            let items = (byDay[sel] ?? []).sorted { $0.createdAt > $1.createdAt }
            VStack(alignment: .leading, spacing: 8) {
                Text(selectedDayTitle(sel))
                    .font(.system(size: 12, weight: .medium, design: .serif))
                    .foregroundColor(.orange.opacity(0.7))

                if !storeManager.canViewHistory(on: sel) {
                    LockedHistoryNotice(count: items.count) { showPaywall = true }
                } else if items.isEmpty {
                    Text("이 날의 재는 남아 있지 않아요")
                        .font(.system(size: 12, design: .serif))
                        .foregroundColor(.gray.opacity(0.45))
                        .padding(.vertical, 4)
                } else {
                    ForEach(items) { item in
                        ReflectionRow(item: item,
                                      urn: reflectionManager.urns.first(where: { $0.id == item.urnId }))
                            .draggable(item.id.uuidString) {
                                ReflectionRow(
                                    item: item,
                                    urn: reflectionManager.urns.first(where: { $0.id == item.urnId })
                                )
                                .opacity(0.85)
                                .frame(maxWidth: 280)
                            }
                            .onTapGesture { onEdit(item) }
                            .contextMenu {
                                Button(role: .destructive) {
                                    reflectionManager.delete(id: item.id)
                                } label: {
                                    Label("삭제", systemImage: "trash")
                                }
                            }
                    }

                    Text("회고를 항아리로 끌어다 옮길 수 있어요")
                        .font(.system(size: 10, design: .serif))
                        .foregroundColor(.gray.opacity(0.4))
                }
            }
        } else {
            Text("잔불을 탭하면 그날의 회고가 나와요")
                .font(.system(size: 11, design: .serif))
                .foregroundColor(.gray.opacity(0.4))
        }
    }

    private func selectedDayTitle(_ day: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale.current
        f.setLocalizedDateFormatFromTemplate("MdE")
        return f.string(from: day)
    }
}

// MARK: - Ash Detail (항아리 열어보기)
// 달 항아리와 내 항아리를 같은 화면으로 연다. 무엇을 열었느냐만 다르고
// 보여주는 것(항아리 그림 · 색 구성 · 담긴 재 목록)은 같다.

struct AshDetailView: View {
    @EnvironmentObject var reflectionManager: ReflectionManager
    @EnvironmentObject var storeManager: StoreManager
    @Environment(\.dismiss) private var dismiss

    let scope: ReflectionUrnView.AshScope
    var onEdit: (DayReflection) -> Void

    @State private var showEditUrn = false
    @State private var showPaywall = false

    private var urn: Urn? {
        if case .urn(let u) = scope { return u }
        return nil
    }

    private var items: [DayReflection] {
        switch scope {
        case .urn(let u):   return reflectionManager.reflections(in: u)
        case .month(let m): return reflectionManager.reflections(inMonth: m)
                                    .sorted { $0.createdAt > $1.createdAt }
        }
    }

    private var seed: String {
        switch scope {
        case .urn(let u):   return u.id.uuidString
        case .month(let m): return "month-\(m.timeIntervalSinceReferenceDate)"
        }
    }

    private var fillLevel: Double {
        switch scope {
        case .urn(let u):   return reflectionManager.fillLevel(for: u)
        case .month(let m): return reflectionManager.fillLevel(ofMonth: m)
        }
    }

    private var counts: [ReflectionCategory: Int] {
        switch scope {
        case .urn(let u):   return reflectionManager.categoryCounts(for: u)
        case .month(let m): return reflectionManager.categoryCounts(ofMonth: m)
        }
    }

    private var navTitle: String {
        switch scope {
        case .urn(let u):
            return "\(u.emoji) \(u.name)"
        case .month(let m):
            let f = DateFormatter()
            f.locale = Locale.current
            f.setLocalizedDateFormatFromTemplate("yMMMM")
            return f.string(from: m)
        }
    }

    var body: some View {
        NavigationView {
            ZStack {
                Color(red: 0.08, green: 0.06, blue: 0.04).ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 18) {
                        MixedAshUrnVisual(seed: seed, fillLevel: fillLevel, counts: counts)
                            .frame(width: 180, height: 200)
                            .padding(.top, 8)

                        countsBreakdown

                        if items.isEmpty {
                            Text(emptyMessage)
                                .font(.system(size: 13))
                                .foregroundColor(.gray.opacity(0.5))
                                .padding(.top, 12)
                        } else {
                            let lockedCount = items.filter { !storeManager.canViewHistory(on: $0.date) }.count
                            VStack(spacing: 8) {
                                if lockedCount > 0 {
                                    LockedHistoryNotice(count: lockedCount) { showPaywall = true }
                                        .padding(.bottom, 2)
                                }
                                ForEach(items) { item in
                                    row(item)
                                }
                            }
                            .padding(.horizontal, 16)
                        }
                    }
                    .padding(.bottom, 40)
                }
            }
            .navigationTitle(navTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("닫기") { dismiss() }
                        .foregroundColor(.gray)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    if let urn {
                        Menu {
                            Button {
                                showEditUrn = true
                            } label: {
                                Label("이름 변경", systemImage: "pencil")
                            }
                            Button(role: .destructive) {
                                reflectionManager.deleteUrn(id: urn.id)
                                dismiss()
                            } label: {
                                Label("항아리 삭제", systemImage: "trash")
                            }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                                .foregroundColor(.orange)
                        }
                    }
                }
            }
        }
        .sheet(isPresented: $showEditUrn) {
            if let urn {
                UrnEditView(editing: urn)
                    .environmentObject(reflectionManager)
            }
        }
        .sheet(isPresented: $showPaywall) {
            PaywallView()
                .environmentObject(storeManager)
        }
    }

    private var emptyMessage: String {
        switch scope {
        case .urn:   return String(localized: "아직 비어 있어요.")
        case .month: return String(localized: "이 달엔 담긴 재가 없어요.")
        }
    }

    @ViewBuilder
    private func row(_ item: DayReflection) -> some View {
        let itemUrn = reflectionManager.urns.first(where: { $0.id == item.urnId })
        if storeManager.canViewHistory(on: item.date) {
            ReflectionRow(item: item, urn: itemUrn)
                .onTapGesture {
                    dismiss()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                        onEdit(item)
                    }
                }
                .contextMenu {
                    Button(role: .destructive) {
                        reflectionManager.delete(id: item.id)
                    } label: {
                        Label("삭제", systemImage: "trash")
                    }
                }
        } else {
            ReflectionRow(item: item, urn: itemUrn)
                .ashLockVeil()
                .onTapGesture { showPaywall = true }
        }
    }

    private var countsBreakdown: some View {
        let counts = self.counts
        return HStack(spacing: 8) {
            ForEach([ReflectionCategory.forged, .missed, .stop, .accept, .scattered], id: \.self) { cat in
                VStack(spacing: 4) {
                    Circle()
                        .fill(Color(red: cat.particleColor.0, green: cat.particleColor.1, blue: cat.particleColor.2))
                        .frame(width: 10, height: 10)
                    Text("\(counts[cat] ?? 0)")
                        .font(.system(size: 14, weight: .semibold, design: .monospaced))
                        .foregroundColor(.orange.opacity(0.85))
                    Text(cat.shortLabel)
                        .font(.system(size: 10))
                        .foregroundColor(.gray.opacity(0.55))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .fill(Color.white.opacity(0.025))
                )
            }
        }
        .padding(.horizontal, 16)
    }
}

// MARK: - Urn Edit

struct UrnEditView: View {
    @EnvironmentObject var reflectionManager: ReflectionManager
    @Environment(\.dismiss) private var dismiss

    let editing: Urn?

    @State private var name: String = ""
    @State private var emoji: String = "🏺"
    @FocusState private var focused: Bool

    private let emojis = ["🏺", "🔥", "🌱", "💪", "📚", "💼", "❤️", "🎯", "🏃", "✍️", "🧘", "🎨", "🎵", "💡", "🌙", "⭐️"]

    var body: some View {
        NavigationView {
            ZStack {
                Color(red: 0.08, green: 0.06, blue: 0.04).ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        Text(editing == nil ? String(localized: "새 항아리") : String(localized: "항아리 수정"))
                            .font(.system(size: 20, weight: .semibold, design: .serif))
                            .foregroundColor(.orange.opacity(0.9))

                        VStack(alignment: .leading, spacing: 10) {
                            Text("이모지")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(.gray.opacity(0.6))
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(emojis, id: \.self) { e in
                                        Button { emoji = e } label: {
                                            Text(e)
                                                .font(.system(size: 24))
                                                .padding(8)
                                                .background(
                                                    Circle().fill(emoji == e
                                                        ? Color.orange.opacity(0.2)
                                                        : Color.white.opacity(0.05))
                                                )
                                                .overlay(
                                                    Circle().stroke(emoji == e
                                                        ? Color.orange.opacity(0.5)
                                                        : Color.clear, lineWidth: 2)
                                                )
                                        }
                                    }
                                }
                            }
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            Text("이름")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(.gray.opacity(0.6))
                            TextField("예: 운동, 관계, 올해의 도전", text: $name)
                                .font(.system(size: 16))
                                .foregroundColor(.orange.opacity(0.9))
                                .focused($focused)
                                .padding(14)
                                .background(
                                    RoundedRectangle(cornerRadius: 12)
                                        .fill(Color.white.opacity(0.04))
                                        .overlay(RoundedRectangle(cornerRadius: 12)
                                            .stroke(Color.orange.opacity(0.15), lineWidth: 1))
                                )
                        }
                    }
                    .padding(20)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("취소") { dismiss() }
                        .foregroundColor(.gray)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(editing == nil ? String(localized: "만들기") : String(localized: "저장")) { save() }
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(canSave ? .orange : .gray)
                        .disabled(!canSave)
                }
            }
        }
        .onAppear {
            if let e = editing {
                name = e.name
                emoji = e.emoji
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                focused = true
            }
        }
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if var e = editing {
            e.name = trimmed
            e.emoji = emoji
            reflectionManager.updateUrn(e)
        } else {
            reflectionManager.createUrn(name: trimmed, emoji: emoji)
        }
        dismiss()
    }
}

// MARK: - Input View

struct ReflectionInputView: View {
    @EnvironmentObject var reflectionManager: ReflectionManager
    @EnvironmentObject var storeManager: StoreManager
    @Environment(\.dismiss) private var dismiss

    let existing: DayReflection?
    /// 새 회고를 과거 날짜로 시작할 때 쓰인다 (기록 공백 회수). nil 이면 오늘.
    let initialDate: Date?

    @State private var text: String = ""
    @State private var keyword: String = ""
    @State private var tomorrowIntent: String = ""
    @State private var date: Date = Date()
    @State private var selectedUrnId: UUID? = nil
    @State private var hasIntent: Bool? = nil
    @State private var spentTime: Bool? = nil
    @State private var driftFeeling: DriftFeeling? = nil
    @State private var currentStep: InputStep = .text
    @State private var sheetDetent: PresentationDetent = .height(340)
    @State private var savedReflectionId: UUID? = nil
    @State private var saveStatus: SaveStatus = .idle
    @State private var saveWorkItem: DispatchWorkItem? = nil
    @State private var classificationPoint: CGPoint? = nil
    @FocusState private var focusedField: FocusField?

    private enum SaveStatus { case idle, scheduled, saved }
    private enum InputStep: Int, CaseIterable { case text = 0, category, tomorrow }
    private enum FocusField: Hashable { case body, tomorrow }

    private func focusField(for step: InputStep) -> FocusField? {
        switch step {
        case .text: return .body
        case .category: return nil  // 분류 그래프가 키보드에 가리지 않도록 키보드를 내림
        case .tomorrow: return .tomorrow
        }
    }

    @State private var showCreateUrn = false
    @State private var showPaywall = false

    private let suggestions = [
        String(localized: "성장"), String(localized: "감사"), String(localized: "도전"), String(localized: "휴식"),
        String(localized: "배움"), String(localized: "관계"), String(localized: "실수"), String(localized: "기쁨")
    ]

    init(existing: DayReflection?, initialDate: Date? = nil) {
        self.existing = existing
        self.initialDate = initialDate
    }

    var body: some View {
        ZStack(alignment: .top) {
            Color(red: 0.08, green: 0.06, blue: 0.04).ignoresSafeArea()

            VStack(spacing: 0) {
                chromeBar
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        stepContent
                            .padding(.horizontal, 22)
                            .padding(.top, 4)
                            .id(currentStep)
                            .transition(.opacity.combined(with: .move(edge: .trailing)))

                        HStack {
                            if currentStep == .tomorrow {
                                newEntryButton
                                Spacer()
                                closeButton
                            } else {
                                Spacer()
                                nextButton
                            }
                        }
                        .padding(.horizontal, 22)
                        .padding(.top, 6)

                        stepDots
                            .padding(.top, 2)

                        if (existing != nil || initialDate != nil) && currentStep == .text {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("날짜")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundColor(.gray.opacity(0.55))
                                DatePicker("", selection: $date, displayedComponents: [.date])
                                    .datePickerStyle(.compact)
                                    .colorScheme(.dark)
                                    .tint(.orange)
                                    .labelsHidden()
                            }
                            .padding(.horizontal, 22)
                            .padding(.top, 8)
                        }
                    }
                    .padding(.bottom, 24)
                }
                .scrollDismissesKeyboard(.interactively)
            }
        }
        .sheet(isPresented: $showCreateUrn) {
            UrnEditView(editing: nil)
                .environmentObject(reflectionManager)
        }
        .sheet(isPresented: $showPaywall) {
            PaywallView()
                .environmentObject(storeManager)
        }
        .presentationDetents(detentSet, selection: $sheetDetent)
        .presentationDragIndicator(.visible)
        .onAppear { setup() }
        .onDisappear { flushPendingSave() }
        .onChange(of: text) { _ in scheduleAutoSave() }
        .onChange(of: keyword) { _ in scheduleAutoSave() }
        .onChange(of: tomorrowIntent) { _ in scheduleAutoSave() }
        .onChange(of: hasIntent) { _ in scheduleAutoSave() }
        .onChange(of: spentTime) { _ in scheduleAutoSave() }
        .onChange(of: driftFeeling) { _ in scheduleAutoSave() }
        .onChange(of: selectedUrnId) { _ in scheduleAutoSave() }
        .onChange(of: classificationPoint) { _ in scheduleAutoSave() }
    }

    private var detentSet: Set<PresentationDetent> {
        switch currentStep {
        case .category: return [.large]
        default: return [.height(340), .large]
        }
    }

    // MARK: - Chrome Bar (작은 상단)

    private var chromeBar: some View {
        HStack {
            Button {
                flushPendingSave()
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.gray.opacity(0.75))
                    .frame(width: 38, height: 38)
            }
            .accessibilityLabel("닫기 — 지금까지 적은 내용은 저장됩니다")

            Spacer()

            saveIndicator
                .padding(.trailing, 6)
        }
        .padding(.horizontal, 16)
        .padding(.top, 22)
        .padding(.bottom, 6)
    }

    @ViewBuilder
    private var saveIndicator: some View {
        switch saveStatus {
        case .idle:
            // 비어 있을 때 — 자리를 잡고 있되 거의 안 보이게
            HStack(spacing: 5) {
                Image(systemName: "circle.dotted")
                    .font(.system(size: 15))
                Text("자동 저장")
                    .font(.system(size: 11, design: .serif))
            }
            .foregroundColor(.gray.opacity(0.35))
            .accessibilityLabel("아직 적힌 내용이 없습니다")

        case .scheduled:
            HStack(spacing: 5) {
                Image(systemName: "circle.dotted")
                    .font(.system(size: 15))
                Text("저장 중…")
                    .font(.system(size: 11, design: .serif))
            }
            .foregroundColor(.orange.opacity(0.7))
            .accessibilityLabel("저장 중")

        case .saved:
            HStack(spacing: 5) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 16))
                Text("저장됨")
                    .font(.system(size: 11, weight: .medium, design: .serif))
            }
            .foregroundColor(Color(red: 0.30, green: 0.78, blue: 0.42))
            .accessibilityLabel("저장됨")
        }
    }

    // MARK: - Wizard Steps

    @ViewBuilder
    private var stepContent: some View {
        switch currentStep {
        case .text:
            textEditor
        case .category:
            classificationSection
        case .tomorrow:
            tomorrowIntentSection
        }
    }

    private var stepDots: some View {
        HStack(spacing: 6) {
            ForEach(InputStep.allCases, id: \.rawValue) { step in
                Button {
                    goTo(step)
                } label: {
                    Circle()
                        .fill(step == currentStep ? Color.orange : Color.orange.opacity(0.18))
                        .frame(width: step == currentStep ? 8 : 5,
                               height: step == currentStep ? 8 : 5)
                }
                .accessibilityLabel(accessibilityLabel(for: step))
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func accessibilityLabel(for step: InputStep) -> String {
        switch step {
        case .text: return String(localized: "본문 단계")
        case .category: return String(localized: "분류 단계")
        case .tomorrow: return String(localized: "내일 메모 단계")
        }
    }

    private var nextButton: some View {
        Button {
            advance()
        } label: {
            HStack(spacing: 6) {
                Text(nextLabel)
                    .font(.system(size: 14, weight: .semibold, design: .serif))
                Image(systemName: nextIcon)
                    .font(.system(size: 11, weight: .semibold))
            }
            .foregroundColor(canAdvance ? .white : .gray.opacity(0.4))
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(
                Capsule()
                    .fill(canAdvance ? Color.orange.opacity(0.85) : Color.white.opacity(0.04))
            )
        }
        .disabled(!canAdvance)
        .accessibilityLabel(nextLabel)
        .accessibilityHint(nextHint)
    }

    /// .tomorrow step 좌측 — 현재 입력을 저장하고 새 회고 시작
    private var newEntryButton: some View {
        Button {
            startNewEntry()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "plus.circle")
                    .font(.system(size: 11, weight: .semibold))
                Text("새 회고")
                    .font(.system(size: 14, weight: .semibold, design: .serif))
            }
            .foregroundColor(canAdvance ? .orange.opacity(0.9) : .gray.opacity(0.4))
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(
                Capsule()
                    .fill(Color.white.opacity(0.04))
                    .overlay(
                        Capsule().stroke(
                            canAdvance ? Color.orange.opacity(0.45) : Color.orange.opacity(0.15),
                            lineWidth: 1
                        )
                    )
            )
        }
        .disabled(!canAdvance)
        .accessibilityLabel("새 회고")
        .accessibilityHint("지금까지 적은 회고를 저장하고 빈 입력칸으로 넘어갑니다")
    }

    /// .tomorrow step 우측 — 시트를 닫고 마침
    private var closeButton: some View {
        Button {
            flushPendingSave()
            dismiss()
        } label: {
            HStack(spacing: 6) {
                Text("닫기")
                    .font(.system(size: 14, weight: .semibold, design: .serif))
                Image(systemName: "checkmark")
                    .font(.system(size: 11, weight: .semibold))
            }
            .foregroundColor(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(
                Capsule().fill(Color.orange.opacity(0.85))
            )
        }
        .accessibilityLabel("닫기")
        .accessibilityHint("저장하고 시트를 닫습니다")
    }

    private var nextLabel: String {
        currentStep == .tomorrow ? String(localized: "새 회고") : String(localized: "다음")
    }

    private var nextIcon: String {
        currentStep == .tomorrow ? "plus.circle" : "arrow.right"
    }

    private var nextHint: String {
        switch currentStep {
        case .text:     return String(localized: "본문을 저장하고 분류 단계로 이동합니다")
        case .category: return String(localized: "분류를 저장하고 내일 메모 단계로 이동합니다")
        case .tomorrow: return String(localized: "저장하고 새 회고를 시작합니다")
        }
    }

    private var canAdvance: Bool {
        // text 단계에서만 본문 필수. 나머지는 비워두고 건너뛰기 가능.
        if currentStep == .text {
            return !trimmed.isEmpty && selectedUrnId != nil
        }
        return selectedUrnId != nil
    }

    private func advance() {
        flushPendingSave()

        if let next = InputStep(rawValue: currentStep.rawValue + 1) {
            let gen = UISelectionFeedbackGenerator()
            gen.selectionChanged()
            if next == .category {
                // 분류 단계: 키보드 내리고 시트 풀스크린으로 펼침
                focusedField = nil
                sheetDetent = .large
            } else {
                focusedField = focusField(for: next)
                if next == .tomorrow { sheetDetent = .large }
            }
            withAnimation(.easeInOut(duration: 0.22)) {
                currentStep = next
                // 분류 그래프 단계는 하프모달로는 다 안 보임 — 시트를 끝까지 올림
                if next == .category { sheetDetent = .large }
            }
        } else {
            startNewEntry()
        }
    }

    private func goTo(_ step: InputStep) {
        guard step != currentStep else { return }
        flushPendingSave()
        let gen = UISelectionFeedbackGenerator()
        gen.selectionChanged()
        if step == .category {
            focusedField = nil
            sheetDetent = .large
        } else {
            focusedField = focusField(for: step)
        }
        withAnimation(.easeInOut(duration: 0.22)) {
            currentStep = step
            // 분류 그래프 단계는 하프모달로는 다 안 보임 — 시트를 끝까지 올림
            if step == .category { sheetDetent = .large }
        }
    }

    private func startNewEntry() {
        flushPendingSave()

        let gen = UINotificationFeedbackGenerator()
        gen.notificationOccurred(.success)

        withAnimation(.easeInOut(duration: 0.2)) {
            text = ""
            keyword = ""
            tomorrowIntent = ""
            hasIntent = nil
            spentTime = nil
            driftFeeling = nil
            classificationPoint = nil
            currentStep = .text
        }

        savedReflectionId = nil
        saveStatus = .idle

        focusedField = .body
    }

    // MARK: - Sections

    private var textEditor: some View {
        TextField(
            existing == nil ? String(localized: "오늘 하루, 한 줄로 남겨봐요.") : String(localized: "회고를 수정합니다."),
            text: $text,
            axis: .vertical
        )
        .lineLimit(1...8)
        .focused($focusedField, equals: .body)
        .font(.system(size: 20, design: .serif))
        .foregroundColor(.orange.opacity(0.95))
        .tint(.orange)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.white.opacity(0.05))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.orange.opacity(focusedField == .body ? 0.35 : 0.18), lineWidth: 1)
                )
        )
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("다음") { if canAdvance { advance() } }
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(canAdvance ? .orange : .gray.opacity(0.4))
                    .disabled(!canAdvance)
            }
        }
    }

    // MARK: - Urn Hint (작은 라벨)

    @ViewBuilder
    private var urnHintLabel: some View {
        if let urn = reflectionManager.urns.first(where: { $0.id == selectedUrnId }) {
            Button {
                // 현재 입력한 옵션이 어디까지인지 한눈에 볼 수 있게 본문 단계로 돌아감
                goTo(.text)
            } label: {
                HStack(spacing: 6) {
                    Text(urn.emoji).font(.system(size: 13))
                    Text(urn.name)
                        .font(.system(size: 13, weight: .medium, design: .serif))

                    if let cat = previewCategory {
                        let rgb = cat.particleColor
                        Circle()
                            .fill(Color(red: rgb.0, green: rgb.1, blue: rgb.2))
                            .frame(width: 6, height: 6)
                    }
                    if !keyword.isEmpty {
                        Text("#")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    if !tomorrowIntent.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Image(systemName: "sunrise")
                            .font(.system(size: 10))
                    }
                }
                .foregroundColor(.orange.opacity(0.7))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    Capsule()
                        .fill(Color.white.opacity(0.04))
                        .overlay(Capsule().stroke(Color.orange.opacity(0.22), lineWidth: 1))
                )
            }
            .accessibilityLabel("\(urn.name) 항아리")
            .accessibilityHint("탭하여 본문 단계로 돌아감")
        }
    }

    private var urnPicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("어느 항아리에 담을까요?")
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(.gray.opacity(0.55))

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(reflectionManager.urns) { urn in
                        Button {
                            selectedUrnId = urn.id
                        } label: {
                            HStack(spacing: 5) {
                                Text(urn.emoji).font(.system(size: 14))
                                Text(urn.name)
                                    .font(.system(size: 13, weight: selectedUrnId == urn.id ? .semibold : .regular))
                            }
                            .foregroundColor(selectedUrnId == urn.id ? .orange : .gray.opacity(0.65))
                            .padding(.vertical, 8)
                            .padding(.horizontal, 14)
                            .background(
                                Capsule()
                                    .fill(selectedUrnId == urn.id
                                          ? Color.orange.opacity(0.15)
                                          : Color.white.opacity(0.04))
                                    .overlay(Capsule().stroke(selectedUrnId == urn.id
                                        ? Color.orange.opacity(0.45)
                                        : Color.orange.opacity(0.10), lineWidth: 1))
                            )
                        }
                    }
                    Button {
                        if storeManager.canAddUrn(currentCount: reflectionManager.urns.count) {
                            showCreateUrn = true
                        } else {
                            showPaywall = true
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "plus")
                                .font(.system(size: 12, weight: .semibold))
                            Text("새 항아리")
                                .font(.system(size: 13))
                        }
                        .foregroundColor(.gray.opacity(0.7))
                        .padding(.vertical, 8)
                        .padding(.horizontal, 14)
                        .background(
                            Capsule()
                                .fill(Color.white.opacity(0.03))
                                .overlay(Capsule().stroke(Color.gray.opacity(0.25), style: StrokeStyle(lineWidth: 1, dash: [3])))
                        )
                    }
                }
            }
        }
    }

    private var classificationSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            // 헤더 자리에 안내 또는 카테고리 미리보기 — 그래프 아래엔 아무것도 추가 안 함
            classificationHeader

            ClassificationGraph(
                point: $classificationPoint,
                onPick: applyClassificationPoint
            )
            .frame(height: 220)
        }
    }

    @ViewBuilder
    private var classificationHeader: some View {
        if let cat = previewCategory {
            HStack(spacing: 6) {
                let rgb = cat.particleColor
                Circle()
                    .fill(Color(red: rgb.0, green: rgb.1, blue: rgb.2))
                    .frame(width: 9, height: 9)
                Text("→ \(cat.title)")
                    .font(.system(size: 13, weight: .medium, design: .serif))
                    .foregroundColor(.orange.opacity(0.85))
            }
        } else {
            Text("오늘은 어떤 하루였나요? — 콕 찍어보세요")
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(.gray.opacity(0.6))
        }
    }

    private func applyClassificationPoint(_ p: CGPoint) {
        hasIntent = p.x > 0.5
        spentTime = p.y > 0.5
        // 좌상 분면 (의지❌ 시간⭕️)은 accept 고정.  stop은 신규 작성에서 더 이상 만들어지지 않음.
        driftFeeling = (p.x < 0.5 && p.y > 0.5) ? .accept : nil
    }

    private func classificationToggle(title: String,
                                      yesLabel: String,
                                      noLabel: String,
                                      value: Binding<Bool?>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(.orange.opacity(0.75))
            HStack(spacing: 8) {
                togglePill(label: yesLabel, isOn: value.wrappedValue == true) { value.wrappedValue = true }
                togglePill(label: noLabel,  isOn: value.wrappedValue == false) { value.wrappedValue = false }
            }
        }
    }

    private func togglePill(label: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 13, weight: isOn ? .semibold : .regular))
                .foregroundColor(isOn ? .orange : .gray.opacity(0.65))
                .padding(.vertical, 8)
                .padding(.horizontal, 14)
                .background(
                    Capsule()
                        .fill(isOn ? Color.orange.opacity(0.15) : Color.white.opacity(0.04))
                        .overlay(Capsule().stroke(isOn ? Color.orange.opacity(0.45) : Color.orange.opacity(0.10), lineWidth: 1))
                )
        }
    }

    private var keywordSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("키워드 (선택)")
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(.gray.opacity(0.55))

            TextField("", text: $keyword)
                .font(.system(size: 14))
                .foregroundColor(.orange.opacity(0.9))
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .fill(Color.white.opacity(0.04))
                        .overlay(RoundedRectangle(cornerRadius: 10)
                            .stroke(Color.orange.opacity(0.15), lineWidth: 1))
                )

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(suggestions, id: \.self) { s in
                        Button { keyword = s } label: {
                            Text("#\(s)")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(keyword == s ? .orange : .gray.opacity(0.6))
                                .padding(.vertical, 5)
                                .padding(.horizontal, 10)
                                .background(
                                    Capsule().fill(keyword == s
                                        ? Color.orange.opacity(0.15)
                                        : Color.white.opacity(0.05))
                                )
                        }
                    }
                }
            }
        }
    }

    // MARK: - Tomorrow Intent

    private var tomorrowIntentSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "sunrise")
                    .font(.system(size: 11))
                    .foregroundColor(.orange.opacity(0.7))
                Text(tomorrowQuestion)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.gray.opacity(0.65))
            }

            TextField(tomorrowPlaceholder, text: $tomorrowIntent)
                .font(.system(size: 14, design: .serif))
                .foregroundColor(.orange.opacity(0.9))
                .focused($focusedField, equals: .tomorrow)
                .submitLabel(.done)
                .onSubmit { flushPendingSave(); dismiss() }
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .fill(Color.white.opacity(0.04))
                        .overlay(RoundedRectangle(cornerRadius: 10)
                            .stroke(Color.orange.opacity(0.18), lineWidth: 1))
                )

            Text("내일 아침, 양피지 상단에 띠로 떠올라 하루와 함께 타들어가요.")
                .font(.system(size: 10))
                .foregroundColor(.gray.opacity(0.45))
        }
    }

    /// 사용자가 그래프에서 찍은 분류에 따라 "내일 어떻게?" 질문 자체가 달라짐.
    private var tomorrowQuestion: String {
        guard let cat = previewCategory else { return String(localized: "내일 어떻게 해볼까요?") }
        switch cat {
        case .forged:    return String(localized: "더 잘 하려면 내일 무엇을 할까요?")
        case .missed:    return String(localized: "내일 새롭게 어떤 걸 시도해볼까요?")
        case .accept:    return String(localized: "이 시간을 내일은 어떻게 다룰까요?")
        case .stop:      return String(localized: "내일은 무엇을 끊어낼까요?")
        case .scattered: return String(localized: "내일은 어떻게 다르게 보낼까요?")
        case .uncategorized: return String(localized: "내일 어떻게 해볼까요?")
        }
    }

    private var tomorrowPlaceholder: String {
        guard let cat = previewCategory else { return String(localized: "예: 점심 직후 운동 30분") }
        switch cat {
        case .forged:    return String(localized: "예: 운동 시간을 30분 늘리기")
        case .missed:    return String(localized: "예: 점심 직후 운동 30분")
        case .accept:    return String(localized: "예: 산책 20분으로 바꾸기")
        case .stop:      return String(localized: "예: SNS 사용 15분 제한")
        case .scattered: return String(localized: "예: 책 한 챕터 읽기")
        case .uncategorized: return String(localized: "예: 점심 직후 운동 30분")
        }
    }

    // MARK: - Helpers

    private var trimmed: String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var previewCategory: ReflectionCategory? {
        guard let i = hasIntent, let t = spentTime else { return nil }
        switch (i, t) {
        case (true, true):   return .forged
        case (true, false):  return .missed
        case (false, true):  return nil  // 분기 필요 (stop/accept)
        case (false, false): return .scattered
        }
    }

    private var canSave: Bool {
        guard !trimmed.isEmpty else { return false }
        guard selectedUrnId != nil else { return false }
        return true
    }

    private func setup() {
        if let e = existing {
            text = e.text
            keyword = e.keyword ?? ""
            date = e.date
            selectedUrnId = e.urnId
            switch e.category {
            case .forged:    hasIntent = true;  spentTime = true
            case .missed:    hasIntent = true;  spentTime = false
            case .stop:      hasIntent = false; spentTime = true; driftFeeling = .stop
            case .accept:    hasIntent = false; spentTime = true; driftFeeling = .accept
            case .scattered: hasIntent = false; spentTime = false
            case .uncategorized: break
            }
            tomorrowIntent = e.tomorrowIntent ?? ""
            savedReflectionId = e.id
            saveStatus = .saved
            // 저장된 정확한 좌표가 있으면 그걸 복원.  없으면 카테고리에서 분면 대표 좌표로 역산.
            if let saved = e.classificationPoint {
                classificationPoint = saved
            } else {
                switch e.category {
                case .forged:    classificationPoint = CGPoint(x: 0.75, y: 0.75)
                case .missed:    classificationPoint = CGPoint(x: 0.75, y: 0.25)
                case .stop, .accept:
                                    classificationPoint = CGPoint(x: 0.25, y: 0.75)
                case .scattered: classificationPoint = CGPoint(x: 0.25, y: 0.25)
                case .uncategorized: classificationPoint = nil
                }
            }
        } else {
            date = initialDate ?? Date()
            if reflectionManager.urns.count == 1 {
                selectedUrnId = reflectionManager.urns.first?.id
            } else if let first = reflectionManager.urns.first {
                selectedUrnId = first.id
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            focusedField = focusField(for: currentStep)
        }
    }


    // MARK: - Autosave

    private func canAutoSave() -> Bool {
        guard !trimmed.isEmpty, selectedUrnId != nil else { return false }
        // 분류가 (의지❌, 시간⭕️)인데 drift 미선택이면 카테고리 확정 불가 → 저장 보류
        if hasIntent == false, spentTime == true, driftFeeling == nil {
            return false
        }
        return true
    }

    private func scheduleAutoSave() {
        saveWorkItem?.cancel()

        guard canAutoSave() else {
            // 텍스트가 비어 있거나 조건 미충족이면 인디케이터를 idle로 되돌림
            // 단, 이미 저장된 회고가 있고 사용자가 더 입력 중이면 saved 상태 유지
            if savedReflectionId == nil {
                saveStatus = .idle
            }
            return
        }

        saveStatus = .scheduled
        let work = DispatchWorkItem { performAutoSave() }
        saveWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7, execute: work)
    }

    private func flushPendingSave() {
        // 시트가 닫히거나 명시적 flush가 필요할 때 debounce를 건너뛰고 즉시 저장
        saveWorkItem?.cancel()
        saveWorkItem = nil
        guard canAutoSave() else { return }
        performAutoSave()
    }

    private func performAutoSave() {
        guard let urnId = selectedUrnId, !trimmed.isEmpty else { return }

        let cat: ReflectionCategory = {
            if let i = hasIntent, let t = spentTime,
               let resolved = ReflectionCategory.from(intent: i, spentTime: t, drift: driftFeeling) {
                return resolved
            }
            return .uncategorized
        }()

        let trimmedIntent = tomorrowIntent.trimmingCharacters(in: .whitespacesAndNewlines)
        let intentToSave: String? = trimmedIntent.isEmpty ? nil : trimmedIntent
        let kw = keyword.isEmpty ? nil : keyword

        if let id = savedReflectionId,
           let existingRec = reflectionManager.reflections.first(where: { $0.id == id }) {
            // 이미 저장된 회고를 갱신
            var updated = existingRec
            updated.text = trimmed
            updated.urnId = urnId
            updated.category = cat
            updated.keyword = kw
            updated.tomorrowIntent = intentToSave
            updated.classificationPoint = classificationPoint
            updated.date = DayReflection.normalize(date)
            reflectionManager.update(updated)
        } else {
            // 새 회고 생성
            let created = reflectionManager.add(
                text: trimmed,
                urnId: urnId,
                category: cat,
                keyword: keyword,
                tomorrowIntent: intentToSave,
                classificationPoint: classificationPoint,
                date: date
            )
            savedReflectionId = created.id
        }

        saveStatus = .saved
    }
}

// MARK: - Classification Graph
// 2D 그래프에 손가락으로 콕 찍어 분류.
// X축: 의지 (좌 없음 → 우 있음), Y축: 시간 (하 없음 → 상 들임).
// 4분면 각각 카테고리 색으로 옅게 칠해 사용자가 어느 영역인지 인지하게.

struct ClassificationGraph: View {
    @Binding var point: CGPoint?
    let onPick: (CGPoint) -> Void

    @State private var lastCellX: Int = -1
    @State private var lastCellY: Int = -1
    @State private var isDragging: Bool = false

    private static let cellsPerAxis: Int = 4  // 4×4 = 16칸

    private func cellIndex(of p: CGPoint) -> (Int, Int) {
        let n = Self.cellsPerAxis
        let cx = min(n - 1, max(0, Int(p.x * CGFloat(n))))
        let cy = min(n - 1, max(0, Int(p.y * CGFloat(n))))
        return (cx, cy)
    }

    var body: some View {
        GeometryReader { geo in
            let s = min(geo.size.width, geo.size.height)
            ZStack {
                ClassificationGraphBackground(size: s)

                if let p = point {
                    pinView
                        .position(x: p.x * s, y: (1 - p.y) * s)
                }
            }
            .frame(width: s, height: s)
            .frame(maxWidth: .infinity, alignment: .center)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let x = max(0.04, min(0.96, value.location.x / s))
                        let y = max(0.04, min(0.96, 1 - value.location.y / s))
                        let np = CGPoint(x: x, y: y)

                        // 4×4 = 16칸 격자.  셀 경계를 넘을 때마다 짧은 selection 햅틱.
                        let (cx, cy) = cellIndex(of: np)
                        if !isDragging {
                            isDragging = true
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        } else if cx != lastCellX || cy != lastCellY {
                            UISelectionFeedbackGenerator().selectionChanged()
                        }
                        lastCellX = cx
                        lastCellY = cy

                        point = np
                        onPick(np)
                    }
                    .onEnded { _ in
                        isDragging = false
                        // 손가락 떼면 soft impact 으로 확정 느낌
                        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                    }
            )
            .accessibilityElement()
            .accessibilityLabel("분류 그래프")
            .accessibilityHint("두 축에 따라 손가락으로 콕 찍어 분류합니다")
        }
    }

    private var pinView: some View {
        ZStack {
            Circle()
                .fill(Color.orange.opacity(0.35))
                .frame(width: 28, height: 28)
                .blur(radius: 4)
            Circle()
                .fill(Color.white)
                .frame(width: 14, height: 14)
                .overlay(Circle().stroke(Color.orange, lineWidth: 2.5))
                .shadow(color: .orange.opacity(0.6), radius: 4)
        }
    }
}

// MARK: - Classification Graph Background
// 4분면 배경 + 축 + 라벨.  입력 그래프(ClassificationGraph)와
// 분포 뷰(ReflectionDistributionView)가 공유.

struct ClassificationGraphBackground: View {
    let size: CGFloat

    private static let cellsPerAxis: Int = 4

    var body: some View {
        ZStack {
            quadrants
            quadrantLabels
            axisLines
            axisLabels
        }
    }

    private var quadrants: some View {
        let half = size / 2
        return ZStack {
            // 좌상: accept (의지❌ 시간⭕️) — 황금빛
            Rectangle()
                .fill(Color(red: 0.95, green: 0.78, blue: 0.42).opacity(0.14))
                .frame(width: half, height: half)
                .position(x: half / 2, y: half / 2)

            // 우상: forged (의지⭕️ 시간⭕️) — 따뜻한 주황
            Rectangle()
                .fill(Color(red: 0.92, green: 0.55, blue: 0.25).opacity(0.18))
                .frame(width: half, height: half)
                .position(x: half + half / 2, y: half / 2)

            // 좌하: scattered (의지❌ 시간❌) — 옅은 회색
            Rectangle()
                .fill(Color(red: 0.68, green: 0.66, blue: 0.62).opacity(0.12))
                .frame(width: half, height: half)
                .position(x: half / 2, y: half + half / 2)

            // 우하: missed (의지⭕️ 시간❌) — 옅은 갈색
            Rectangle()
                .fill(Color(red: 0.72, green: 0.62, blue: 0.42).opacity(0.15))
                .frame(width: half, height: half)
                .position(x: half + half / 2, y: half + half / 2)
        }
        .overlay(
            Rectangle()
                .stroke(Color.orange.opacity(0.20), lineWidth: 1)
                .frame(width: size, height: size)
        )
    }

    private var axisLines: some View {
        ZStack {
            // 16칸 격자 — 1/4, 3/4 위치의 옅은 분할선
            Path { p in
                let step = size / CGFloat(Self.cellsPerAxis)
                for i in 1..<Self.cellsPerAxis where i != Self.cellsPerAxis / 2 {
                    let v = step * CGFloat(i)
                    p.move(to: CGPoint(x: v, y: 0))
                    p.addLine(to: CGPoint(x: v, y: size))
                    p.move(to: CGPoint(x: 0, y: v))
                    p.addLine(to: CGPoint(x: size, y: v))
                }
            }
            .stroke(Color.orange.opacity(0.10), style: StrokeStyle(lineWidth: 0.4, dash: [1, 3]))

            // 4분면 주축 — 더 진하게
            Path { p in
                p.move(to: CGPoint(x: size / 2, y: 0))
                p.addLine(to: CGPoint(x: size / 2, y: size))
                p.move(to: CGPoint(x: 0, y: size / 2))
                p.addLine(to: CGPoint(x: size, y: size / 2))
            }
            .stroke(Color.orange.opacity(0.22), style: StrokeStyle(lineWidth: 0.6, dash: [3, 3]))
        }
    }

    private var quadrantLabels: some View {
        ZStack {
            // 우상: forged — 의지⭕️ 시간⭕️
            quadrantLabel(String(localized: "마음먹은 대로 했어"),
                          rgb: (0.92, 0.55, 0.25),
                          at: CGPoint(x: size * 0.74, y: size * 0.32))
            // 좌상: accept — 의지 없이 시간만 들였음
            quadrantLabel(String(localized: "어쩌다 하게 됐어"),
                          rgb: (0.95, 0.78, 0.42),
                          at: CGPoint(x: size * 0.26, y: size * 0.32))
            // 우하: missed — 의지는 있는데 시간을 못 냈음
            quadrantLabel(String(localized: "하려 했는데 못 했어"),
                          rgb: (0.78, 0.66, 0.46),
                          at: CGPoint(x: size * 0.74, y: size * 0.68))
            // 좌하: scattered — 그냥 흘러간 시간
            quadrantLabel(String(localized: "그냥 흘러갔어"),
                          rgb: (0.72, 0.70, 0.66),
                          at: CGPoint(x: size * 0.26, y: size * 0.68))
        }
        .allowsHitTesting(false)
    }

    private func quadrantLabel(_ text: String,
                               rgb: (Double, Double, Double),
                               at: CGPoint) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .semibold, design: .serif))
            .foregroundColor(Color(red: rgb.0, green: rgb.1, blue: rgb.2).opacity(0.85))
            .position(at)
    }

    private var axisLabels: some View {
        ZStack {
            Text("시간을 들였다")
                .font(.system(size: 10, design: .serif))
                .foregroundColor(.gray.opacity(0.7))
                .position(x: size / 2, y: 12)

            Text("시간을 안 들였다")
                .font(.system(size: 10, design: .serif))
                .foregroundColor(.gray.opacity(0.7))
                .position(x: size / 2, y: size - 12)

            Text("의지\n없음")
                .font(.system(size: 10, design: .serif))
                .foregroundColor(.gray.opacity(0.7))
                .multilineTextAlignment(.center)
                .position(x: 22, y: size / 2)

            Text("의지\n있음")
                .font(.system(size: 10, design: .serif))
                .foregroundColor(.gray.opacity(0.7))
                .multilineTextAlignment(.center)
                .position(x: size - 22, y: size / 2)
        }
    }
}

// MARK: - Reflection Distribution (재의 분포)
// 모아온 회고들을 2D 분류 그래프 위에 점으로 뿌려 분포를 보여줌.
// 좌표가 저장된 회고는 정확한 위치에, 좌표 없는 옛 회고는 해당 사분면 안에
// 결정적(seeded) 지터로 흩어 놓음.

struct ReflectionDistributionView: View {
    @EnvironmentObject var reflectionManager: ReflectionManager
    @EnvironmentObject var storeManager: StoreManager

    @State private var showPaywall = false

    private enum Scope: String, CaseIterable {
        case all = "전체"
        case recent30 = "최근 30일"

        var title: String {
            switch self {
            case .all: return String(localized: "전체")
            case .recent30: return String(localized: "최근 30일")
            }
        }
    }
    @State private var scope: Scope = .all

    private struct PlotPoint {
        let point: CGPoint
        let category: ReflectionCategory
        let isDerived: Bool
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header

            if plotted.isEmpty {
                Text("아직 분류된 재가 없어요. 회고를 쓸 때 그래프에 콕 찍어보세요.")
                    .font(.system(size: 12, design: .serif))
                    .foregroundColor(.gray.opacity(0.45))
                    .padding(.vertical, 12)
                    .frame(maxWidth: .infinity, alignment: .center)
            } else {
                graph
                    .frame(height: 250)
                caption
                if lockedCount > 0 {
                    LockedHistoryNotice(count: lockedCount) { showPaywall = true }
                }
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color.white.opacity(0.03))
                .overlay(RoundedRectangle(cornerRadius: 14)
                    .stroke(Color.orange.opacity(0.10), lineWidth: 1))
        )
        .sheet(isPresented: $showPaywall) {
            PaywallView()
                .environmentObject(storeManager)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("재의 분포")
        .accessibilityValue(accessibilitySummary)
    }

    /// "전체" 범위에서 잠금 때문에 그래프에 못 올라간 옛 재의 수.
    private var lockedCount: Int {
        scopeFilteredReflections.count - scopedReflections.count
    }

    // MARK: Data

    private var scopeFilteredReflections: [DayReflection] {
        switch scope {
        case .all:
            return reflectionManager.reflections
        case .recent30:
            guard let cutoff = Calendar.current.date(byAdding: .day, value: -30, to: Date()) else {
                return reflectionManager.reflections
            }
            return reflectionManager.reflections.filter { $0.date >= cutoff }
        }
    }

    /// 무료에서는 1년보다 오래된 재가 분포에서도 빠진다 — 열람 게이트를 우회하지 않도록.
    private var scopedReflections: [DayReflection] {
        scopeFilteredReflections.filter { storeManager.canViewHistory(on: $0.date) }
    }

    private var plotted: [PlotPoint] {
        scopedReflections.compactMap { r in
            if let p = r.classificationPoint {
                return PlotPoint(point: p, category: r.category, isDerived: false)
            }
            // 좌표 없는 옛 회고 — 카테고리 사분면 안에 seeded 지터로 배치
            guard let range = Self.quadrantRange(for: r.category) else { return nil }
            var rng = SeededRNG(seed: UInt64(truncatingIfNeeded: r.id.uuidString.hashValue))
            let x = CGFloat.random(in: range.x, using: &rng)
            let y = CGFloat.random(in: range.y, using: &rng)
            return PlotPoint(point: CGPoint(x: x, y: y), category: r.category, isDerived: true)
        }
    }

    private static func quadrantRange(for cat: ReflectionCategory)
        -> (x: ClosedRange<CGFloat>, y: ClosedRange<CGFloat>)? {
        switch cat {
        case .forged:       return (0.56...0.90, 0.56...0.90)
        case .missed:       return (0.56...0.90, 0.10...0.44)
        case .accept, .stop: return (0.10...0.44, 0.56...0.90)
        case .scattered:    return (0.10...0.44, 0.10...0.44)
        case .uncategorized: return nil
        }
    }

    /// 사분면별 개수 — (좌상 accept, 우상 forged, 좌하 scattered, 우하 missed)
    private var quadrantCounts: (tl: Int, tr: Int, bl: Int, br: Int) {
        var tl = 0, tr = 0, bl = 0, br = 0
        for p in plotted {
            let right = p.point.x > 0.5
            let top = p.point.y > 0.5
            switch (right, top) {
            case (false, true):  tl += 1
            case (true, true):   tr += 1
            case (false, false): bl += 1
            case (true, false):  br += 1
            }
        }
        return (tl, tr, bl, br)
    }

    private var centroid: CGPoint? {
        guard plotted.count >= 3 else { return nil }
        let sx = plotted.reduce(0.0) { $0 + $1.point.x }
        let sy = plotted.reduce(0.0) { $0 + $1.point.y }
        let n = CGFloat(plotted.count)
        return CGPoint(x: sx / n, y: sy / n)
    }

    private var derivedCount: Int {
        plotted.filter(\.isDerived).count
    }

    // MARK: Header

    private var header: some View {
        HStack {
            HStack(spacing: 6) {
                Image(systemName: "chart.dots.scatter")
                    .font(.system(size: 11))
                    .foregroundColor(.orange.opacity(0.6))
                Text("재의 분포")
                    .font(.system(size: 14, weight: .semibold, design: .serif))
                    .foregroundColor(.orange.opacity(0.85))
            }

            Spacer()

            HStack(spacing: 6) {
                ForEach(Scope.allCases, id: \.rawValue) { s in
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) { scope = s }
                    } label: {
                        Text(s.title)
                            .font(.system(size: 11, weight: scope == s ? .semibold : .regular))
                            .foregroundColor(scope == s ? .orange : .gray.opacity(0.55))
                            .padding(.vertical, 5)
                            .padding(.horizontal, 10)
                            .background(
                                Capsule()
                                    .fill(scope == s ? Color.orange.opacity(0.14) : Color.white.opacity(0.04))
                                    .overlay(Capsule().stroke(
                                        scope == s ? Color.orange.opacity(0.40) : Color.clear,
                                        lineWidth: 1))
                            )
                    }
                }
            }
        }
    }

    // MARK: Graph

    private var graph: some View {
        GeometryReader { geo in
            let s = min(geo.size.width, geo.size.height)
            ZStack {
                ClassificationGraphBackground(size: s)
                dotCanvas(size: s)
                quadrantPercentages(size: s)

                if let c = centroid {
                    centroidMarker
                        .position(x: c.x * s, y: (1 - c.y) * s)
                }
            }
            .frame(width: s, height: s)
            .frame(maxWidth: .infinity, alignment: .center)
        }
    }

    private func dotCanvas(size: CGFloat) -> some View {
        Canvas { ctx, _ in
            for item in plotted {
                let x = item.point.x * size
                let y = (1 - item.point.y) * size
                let rgb = item.category.particleColor
                let color = Color(red: rgb.0, green: rgb.1, blue: rgb.2)
                let r: CGFloat = 3.0

                // 글로우
                ctx.opacity = (item.isDerived ? 0.40 : 0.85) * 0.35
                ctx.fill(
                    Path(ellipseIn: CGRect(x: x - r * 2.2, y: y - r * 2.2,
                                           width: r * 4.4, height: r * 4.4)),
                    with: .color(color)
                )
                // 코어
                ctx.opacity = item.isDerived ? 0.40 : 0.85
                ctx.fill(
                    Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                    with: .color(color)
                )
            }
        }
        .frame(width: size, height: size)
        .allowsHitTesting(false)
    }

    private func quadrantPercentages(size: CGFloat) -> some View {
        let counts = quadrantCounts
        let total = max(1, plotted.count)
        func pct(_ n: Int) -> String { "\(Int(round(Double(n) / Double(total) * 100)))%" }

        return ZStack {
            percentLabel(pct(counts.tl), rgb: (0.95, 0.78, 0.42),
                         at: CGPoint(x: size * 0.26, y: size * 0.42), count: counts.tl)
            percentLabel(pct(counts.tr), rgb: (0.92, 0.55, 0.25),
                         at: CGPoint(x: size * 0.74, y: size * 0.42), count: counts.tr)
            percentLabel(pct(counts.bl), rgb: (0.72, 0.70, 0.66),
                         at: CGPoint(x: size * 0.26, y: size * 0.58), count: counts.bl)
            percentLabel(pct(counts.br), rgb: (0.78, 0.66, 0.46),
                         at: CGPoint(x: size * 0.74, y: size * 0.58), count: counts.br)
        }
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func percentLabel(_ text: String,
                              rgb: (Double, Double, Double),
                              at: CGPoint,
                              count: Int) -> some View {
        if count > 0 {
            Text(text)
                .font(.system(size: 15, weight: .bold, design: .serif))
                .foregroundColor(Color(red: rgb.0, green: rgb.1, blue: rgb.2).opacity(0.50))
                .position(at)
        }
    }

    private var centroidMarker: some View {
        ZStack {
            Circle()
                .stroke(Color.white.opacity(0.7), lineWidth: 1.2)
                .frame(width: 11, height: 11)
            Path { p in
                p.move(to: CGPoint(x: 5.5, y: -3))
                p.addLine(to: CGPoint(x: 5.5, y: 2))
                p.move(to: CGPoint(x: 5.5, y: 9))
                p.addLine(to: CGPoint(x: 5.5, y: 14))
                p.move(to: CGPoint(x: -3, y: 5.5))
                p.addLine(to: CGPoint(x: 2, y: 5.5))
                p.move(to: CGPoint(x: 9, y: 5.5))
                p.addLine(to: CGPoint(x: 14, y: 5.5))
            }
            .stroke(Color.white.opacity(0.5), lineWidth: 1)
            .frame(width: 11, height: 11)
        }
    }

    // MARK: Caption

    private var caption: some View {
        HStack(spacing: 4) {
            Text("재 \(plotted.count)개 기준")
            if derivedCount > 0 {
                Text("· 좌표 없는 옛 회고 \(derivedCount)개는 사분면 안에 흩어 표시")
            }
            if centroid != nil {
                Text("· ⊕ 무게중심")
            }
        }
        .font(.system(size: 10, design: .serif))
        .foregroundColor(.gray.opacity(0.4))
    }

    private var accessibilitySummary: String {
        let counts = quadrantCounts
        let total = max(1, plotted.count)
        func pct(_ n: Int) -> Int { Int(round(Double(n) / Double(total) * 100)) }
        return String(localized: "회고 \(plotted.count)개. 마음먹은 대로 했어 \(pct(counts.tr))퍼센트, 어쩌다 하게 됐어 \(pct(counts.tl))퍼센트, 하려 했는데 못 했어 \(pct(counts.br))퍼센트, 그냥 흘러갔어 \(pct(counts.bl))퍼센트")
    }
}

#Preview {
    ReflectionUrnView()
        .environmentObject(ReflectionManager())
        .environmentObject(StoreManager())
        .preferredColorScheme(.dark)
}
