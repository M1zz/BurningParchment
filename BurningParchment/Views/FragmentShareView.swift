// FragmentShareView.swift
// 모은 조각을 이미지로 꺼내 간직한다 (프로).
//
// 조각 한 장은 카드로, 이어 붙인 한 달은 한 장으로. 둘 다 ImageRenderer 로 그려 공유 시트에 넘긴다.
// 이미지는 화면의 라이트/다크와 상관없이 고른 바탕으로 그린다 — 밖으로 나가는 그림은 늘 같아야 한다.

import SwiftUI
import LeeoKit

// MARK: - 바탕

enum FragmentBackdrop: String, CaseIterable, Identifiable {
    case night, parchment, ash

    var id: String { rawValue }

    var label: String {
        switch self {
        case .night:     return String(localized: "밤")
        case .parchment: return String(localized: "양피지")
        case .ash:       return String(localized: "재")
        }
    }

    var background: Color {
        switch self {
        case .night:     return Color(red: 0.07, green: 0.05, blue: 0.04)
        case .parchment: return Color(red: 0.95, green: 0.92, blue: 0.86)
        case .ash:       return Color(red: 0.24, green: 0.23, blue: 0.22)
        }
    }

    /// 이 바탕 위의 글자는 어느 쪽 화면 모드로 읽혀야 하나
    var colorScheme: ColorScheme { self == .parchment ? .light : .dark }

    var ink: Color {
        self == .parchment ? Color(red: 0.16, green: 0.12, blue: 0.08) : Color(red: 0.96, green: 0.92, blue: 0.85)
    }

    var accent: Color {
        self == .parchment ? Color(red: 0.68, green: 0.30, blue: 0.08) : Color(red: 1.0, green: 0.62, blue: 0.22)
    }
}

// MARK: - 조각 한 장 카드

struct FragmentCardImage: View {
    let fragment: ParchmentFragment
    /// 그날의 한 줄. 없으면 불을 끈 때를 적는다.
    let line: String?
    /// 이 조각이 붙어 있는 달 — 찢긴 모양과 그을음이 화면의 조각과 같게
    let sheet: NightSheet
    let backdrop: FragmentBackdrop

    static let size = CGSize(width: 360, height: 450)

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            piece
                .frame(maxWidth: .infinity)
                .frame(height: 190)

            Text(line ?? fragment.longCaption)
                .font(.system(size: 21, weight: .medium, design: .serif))
                .foregroundColor(backdrop.ink)
                .lineSpacing(5)
                .lineLimit(5)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, alignment: .leading)

            Spacer(minLength: 0)

            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(fragment.dateString)
                    Text(fragment.shortCaption)
                }
                .font(.system(size: 12, design: .serif))
                .foregroundColor(backdrop.ink.opacity(0.6))
                Spacer()
                brandMark
            }
        }
        .padding(28)
        .frame(width: Self.size.width, height: Self.size.height)
        .background(backdrop.background)
        .environment(\.colorScheme, backdrop.colorScheme)
    }

    /// 한 달 그림을 크게 그려 이 조각 자리만 남긴다
    private var piece: some View {
        let day = Calendar.current.component(.day, from: fragment.nightDate)
        let width: CGFloat = 960
        let size = CGSize(width: width, height: width / NightSheetView.aspect(rows: sheet.rows))
        let c = NightSheetView.center(of: sheet.index(of: day), rows: sheet.rows, in: size)
        return Color.clear.overlay {
            NightPieceView(sheet: sheet, day: day)
                .frame(width: size.width, height: size.height)
                .offset(x: size.width / 2 - c.x, y: size.height / 2 - c.y)
        }
    }

    private var brandMark: some View {
        HStack(spacing: 4) {
            Image(systemName: "flame.fill")
            Text("불타는 내인생")
        }
        .font(.system(size: 11, weight: .medium, design: .serif))
        .foregroundColor(backdrop.accent.opacity(0.85))
    }
}

// MARK: - 이어 붙인 한 달

struct NightSheetImage: View {
    let sheet: NightSheet
    let backdrop: FragmentBackdrop

    static let size = CGSize(width: 360, height: 450)

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(TimeFormat.formatter("yMMMM").string(from: sheet.month))
                .font(.system(size: 26, weight: .semibold, design: .serif))
                .foregroundColor(backdrop.ink)
            Text("\(sheet.keptCount)번의 밤을 이어 붙였어요")
                .font(.system(size: 14, design: .serif))
                .foregroundColor(backdrop.ink.opacity(0.65))
                .padding(.top, 6)

            Spacer(minLength: 12)
            NightSheetView(sheet: sheet)
                .aspectRatio(NightSheetView.aspect(rows: sheet.rows), contentMode: .fit)
                .padding(.horizontal, -14)
            Spacer(minLength: 12)

            HStack(spacing: 4) {
                Image(systemName: "flame.fill")
                Text("불타는 내인생")
            }
            .font(.system(size: 11, weight: .medium, design: .serif))
            .foregroundColor(backdrop.accent.opacity(0.85))
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(28)
        .frame(width: Self.size.width, height: Self.size.height)
        .background(backdrop.background)
        .environment(\.colorScheme, backdrop.colorScheme)
    }
}

// MARK: - 공유 시트 (미리보기 + 바탕 고르기 + 공유)

struct FragmentShareSheet: View {
    enum Content: Identifiable {
        case card(ParchmentFragment, line: String?, sheet: NightSheet)
        case month(NightSheet)

        var id: String {
            switch self {
            case .card(let fragment, _, _): return fragment.id.uuidString
            case .month(let sheet):      return "\(sheet.month.timeIntervalSinceReferenceDate)"
            }
        }
    }

    let content: Content
    @Environment(\.dismiss) private var dismiss
    @Environment(\.parchmentStyle) private var style
    @State private var backdrop: FragmentBackdrop = .night
    @State private var rendered: UIImage?

    var body: some View {
        NavigationStack {
            ZStack {
                Color.appBackgroundWarm.ignoresSafeArea()

                VStack(spacing: 20) {
                    preview
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .animation(.easeOut(duration: 0.45), value: rendered == nil)

                    Picker("바탕", selection: $backdrop) {
                        ForEach(FragmentBackdrop.allCases) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    if let rendered {
                        ShareLink(item: Image(uiImage: rendered),
                                  preview: SharePreview(shareTitle, image: Image(uiImage: rendered))) {
                            Label("이미지 공유", systemImage: "square.and.arrow.up")
                                .font(.system(size: 16, weight: .semibold, design: .serif))
                                .foregroundColor(.onEmber)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(RoundedRectangle(cornerRadius: 14).fill(Color.ember))
                        }
                    } else {
                        ProgressView().frame(height: 50)
                    }
                }
                .padding(20)
            }
            .navigationTitle(shareTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { dismiss() } label: { Label("닫기", systemImage: "xmark") }
                        .foregroundColor(.ember)
                }
            }
        }
        .task(id: backdrop) { render() }
    }

    private var shareTitle: String {
        switch content {
        case .card:   return String(localized: "조각 카드")
        case .month:  return String(localized: "이어 붙인 밤")
        }
    }

    @ViewBuilder
    private var preview: some View {
        if let rendered {
            Image(uiImage: rendered)
                .resizable()
                .scaledToFit()
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .shadow(color: .appShadow.opacity(0.4), radius: 12, y: 6)
                .accessibilityLabel(shareTitle)
                .transition(.leeoBlur)
        } else {
            Color.clear
        }
    }

    @MainActor
    private func render() {
        let view: AnyView
        switch content {
        case .card(let fragment, let line, let sheet):
            view = AnyView(FragmentCardImage(fragment: fragment, line: line, sheet: sheet, backdrop: backdrop))
        case .month(let sheet):
            view = AnyView(NightSheetImage(sheet: sheet, backdrop: backdrop))
        }
        let renderer = ImageRenderer(content: view.environment(\.parchmentStyle, style)
                                                   .environment(\.layoutDirection, .ofAppLanguage))
        renderer.scale = 3
        rendered = renderer.uiImage
    }
}
