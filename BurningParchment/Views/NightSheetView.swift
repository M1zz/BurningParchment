// NightSheetView.swift
// 이어 붙인 밤의 그림 — 한 달 치 조각을 한 장의 양피지로. 화면과 이미지 공유가 같은 그림을 쓴다.

import SwiftUI

struct NightSheetView: View {
    let sheet: NightSheet
    var picked: Int? = nil
    /// 아직 붙지 않은 조각. 이 칸은 오늘 밤 자리처럼 비워 두고 `NightPieceView` 가 날아와 붙는다.
    var landing: Int? = nil
    var showsDays = true
    @Environment(\.parchmentStyle) private var style
    @Environment(\.colorScheme) private var scheme

    /// 찢긴 가장자리와 그림자가 칸 밖으로 나갈 자리
    static let margin: CGFloat = 14

    static func aspect(rows: Int) -> CGFloat { 7 / (CGFloat(rows) * 1.24) }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Rectangle()
                    .fill(.black)
                    .colorEffect(Self.shader(sheet: sheet, size: geo.size, style: style, scheme: scheme,
                                             picked: picked, landing: landing))
                if showsDays {
                    // 날아오는 조각은 제 숫자를 들고 온다
                    ForEach((1...sheet.dayCount).filter { $0 != landing }, id: \.self) { day in
                        Text(day, format: .number)
                            .font(.system(.body, design: .serif))
                            .foregroundStyle(Self.ink(on: sheet.cell(of: day)))
                            .accessibilityIdentifier([.kept, .smoked].contains(sheet.cell(of: day)) ? "nightSheet.paperDay" : "nightSheet.day")
                            .position(Self.center(of: sheet.index(of: day), rows: sheet.rows, in: geo.size))
                    }
                }
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .burnPicture()
        .accessibilityHidden(true)
    }

    static func ink(on cell: NightSheet.Cell) -> Color {
        switch cell {
        case .kept, .smoked: return Color(red: 0.12, green: 0.07, blue: 0.03)
        case .tonight:       return .ember
        // 종이가 없는 밤도 날짜는 읽혀야 한다 (대비 4.5:1). 지킨 밤과의 차이는 종이가 보여 준다.
        case .outside, .blank, .late: return .ink.opacity(0.78)
        }
    }

    static func center(of index: Int, rows: Int, in size: CGSize) -> CGPoint {
        let w = (size.width - margin * 2) / 7, h = (size.height - margin * 2) / CGFloat(rows)
        return CGPoint(x: margin + (CGFloat(index % 7) + 0.5) * w, y: margin + (CGFloat(index / 7) + 0.5) * h)
    }

    static func shader(sheet: NightSheet, size: CGSize, style: ParchmentStyle, scheme: ColorScheme,
                       picked: Int?, landing: Int?, only: Int? = nil, heat: Double = 0) -> Shader {
        var cells = sheet.cells.map { Float($0.rawValue) }
        if let landing { cells[sheet.index(of: landing)] = Float(NightSheet.Cell.tonight.rawValue) }
        let c = Calendar.current.dateComponents([.year, .month], from: sheet.month)
        let seed = Double(((c.year ?? 0) * 12 + (c.month ?? 0)) % 97)   // 달마다 다르게 찢긴다
        return shader(cells: cells, seed: seed, size: size, style: style, scheme: scheme,
                      only: only.map(sheet.index(of:)), picked: picked.map(sheet.index(of:)), heat: heat)
    }

    static func shader(cells: [Float], seed: Double, size: CGSize, style: ParchmentStyle, scheme: ColorScheme,
                       only: Int? = nil, picked: Int? = nil, heat: Double = 0) -> Shader {
        ShaderLibrary.default.nightSheet(
            .float2(size), .float2(7, CGFloat(cells.count / 7)), .float(margin), .float(seed),
            .floatArray(cells),
            .color(style.paperColors[0]), .color(style.paperColors[3]), .color(.ink), .color(.ember),
            .float(Double(only ?? -1)), .float(Double(picked ?? -1)),
            .float(heat), .float(scheme == .dark ? 0.55 : 0.30))
    }
}

// MARK: - 최근 이레

/// 첫 화면의 조각 띠 — 누르면 한 달이 펼쳐진다
struct NightWeekStrip: View {
    let week: NightWeek
    /// 저녁이다 — 지난 밤들보다 오늘 밤 자리를 말한다
    var isEvening = false
    @Environment(\.dynamicTypeSize) private var typeSize
    private var line: String { isEvening ? week.invitation : week.message }
    @Environment(\.parchmentStyle) private var style
    @Environment(\.colorScheme) private var scheme
    @Environment(\.layoutDirection) private var layoutDirection

    var body: some View {
        VStack(spacing: 2) {
            // 아주 큰 글씨의 저녁에는 단추까지 서므로 말만 남긴다
            if !(isEvening && typeSize.isAccessibilitySize) { pieces }

            Text(line)
                .font(.system(.body, design: .serif).weight(.medium))
                .foregroundStyle(Color.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 10)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("이어 붙인 밤")
        .accessibilityValue(line)
    }

    private var pieces: some View {
        GeometryReader { geo in
            let order = layoutDirection == .rightToLeft ? Array(week.cells.indices.reversed()) : Array(week.cells.indices)
            ZStack {
                Rectangle()
                    .fill(.black)
                    .colorEffect(NightSheetView.shader(cells: order.map { Float(week.cells[$0].rawValue) }, seed: 11,
                                                       size: geo.size, style: style, scheme: scheme))
                ForEach(Array(order.enumerated()), id: \.offset) { slot, i in
                    Text(week.nights[i], format: .dateTime.weekday(.narrow))
                        .font(.system(.body, design: .serif))
                        .foregroundStyle(NightSheetView.ink(on: week.cells[i]))
                        .position(NightSheetView.center(of: slot, rows: 1, in: geo.size))
                }
            }
            .burnPicture()
        }
        .frame(height: 74)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
}

// MARK: - 날아와 붙는 조각

/// 방금 불을 끈 밤의 조각 하나. 손에 든 크기에서 제자리로 내려앉고, 이음새의 열이 천천히 식는다.
struct NightPieceView: View {
    static let flight: TimeInterval = 0.8
    static let cooling: TimeInterval = 1.8

    let sheet: NightSheet
    let day: Int
    /// 손을 떠난 뒤 흐른 시간. 기본은 다 붙고 식은 모습.
    var elapsed: TimeInterval = .infinity
    @Environment(\.parchmentStyle) private var style
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        GeometryReader { geo in
            let c = NightSheetView.center(of: sheet.index(of: day), rows: sheet.rows, in: geo.size)
            // 빠르게 다가와 살며시 내려앉는다
            let away = pow(1 - min(max(elapsed / Self.flight, 0), 1), 3)
            let heat = pow(1 - min(max((elapsed - Self.flight) / Self.cooling, 0), 1), 1.5)
            Rectangle()
                .fill(.black)
                .colorEffect(NightSheetView.shader(sheet: sheet, size: geo.size, style: style, scheme: scheme,
                                                   picked: nil, landing: nil, only: day, heat: heat))
                .scaleEffect(1 + away * 1.6, anchor: UnitPoint(x: c.x / geo.size.width, y: c.y / geo.size.height))
                .rotationEffect(.degrees(away * -9), anchor: UnitPoint(x: c.x / geo.size.width, y: c.y / geo.size.height))
                .offset(x: (geo.size.width / 2 - c.x) * away, y: (geo.size.height * 0.62 - c.y) * away)
        }
        .burnPicture()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - 새 조각이 붙는 한 달

/// 한 달의 그림. 아직 보여 주지 않은 새 조각이 있으면 그 자리를 비워 두었다가 날아와 붙인다.
struct NightSheetStage: View {
    let sheet: NightSheet
    /// 가장 최근 조각
    let newest: ParchmentFragment?
    var picked: Int? = nil
    /// 다른 화면에 가려져 있다 — 보일 때까지 자리를 비워 두고 기다린다
    var isCovered = false

    /// 붙는 움직임을 이미 본 조각
    @AppStorage("nightSheet.landed") private var landedID = ""
    @State private var landing: Int?
    @State private var landingStart: Date?
    @State private var landedCount = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            NightSheetView(sheet: sheet, picked: picked, landing: landing)
            if let landing {
                TimelineView(.animation(paused: landingStart == nil)) { timeline in
                    NightPieceView(sheet: sheet, day: landing,
                                   elapsed: landingStart.map { timeline.date.timeIntervalSince($0) } ?? 0)
                        .opacity(landingStart == nil ? 0 : 1)
                }
            }
        }
        .aspectRatio(NightSheetView.aspect(rows: sheet.rows), contentMode: .fit)
        .onAppear(perform: hold)
        .task(id: isCovered) { await land() }
        .sensoryFeedback(.impact(weight: .medium), trigger: landedCount)
    }

    private func hold() {
        guard let newest, newest.id.uuidString != landedID, landing == nil else { return }
        // 오늘 밤의 조각, 또는 아침에 답해 붙은 어젯밤의 조각만 날아온다
        guard !reduceMotion, newest.nightDate > Date(timeInterval: -3 * 86400, since: Date()),
              let day = sheet.fragments.first(where: { $0.value.id == newest.id })?.key else {
            landedID = newest.id.uuidString
            return
        }
        landing = day
    }

    private func land() async {
        guard !isCovered, landing != nil, let newest else { return }
        landingStart = nil
        do {
            try await Task.sleep(for: .seconds(0.7))      // 화면이 다 올라온 뒤에
            landingStart = Date()
            try await Task.sleep(for: .seconds(NightPieceView.flight))
            landedID = newest.id.uuidString
            landedCount += 1
            try await Task.sleep(for: .seconds(NightPieceView.cooling))
            landing = nil
        } catch {}                                        // 도중에 가려지면 다시 보일 때 처음부터
    }
}

// MARK: - 불을 끈 밤의 첫 화면

/// 불을 끄면 아침까지 다 탄 양피지 대신 이 달이 선다. 누르면 이어 붙인 밤이 펼쳐진다.
struct NightBoardView: View {
    let sheet: NightSheet
    let week: NightWeek
    let comfort: String
    let newest: ParchmentFragment?
    let isCovered: Bool
    /// "취침까지 …" 또는 "기상까지 …"
    let countdown: String

    var body: some View {
        VStack(spacing: 20) {
            Spacer(minLength: 0)
            VStack(spacing: 6) {
                Text(comfort)
                    .font(.system(.title2, design: .serif).weight(.semibold))
                    .foregroundStyle(Color.ember)
                Text(week.arrival)
                    .font(.system(.body, design: .serif).weight(.medium))
                    .foregroundStyle(Color.ink)
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 24)

            NightSheetStage(sheet: sheet, newest: newest, isCovered: isCovered)
                .padding(.horizontal, 10)

            Text(countdown)
                .font(.system(.body, design: .serif))
                .monospacedDigit()
                .foregroundStyle(Color.inkMuted)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("이어 붙인 밤")
    }
}
