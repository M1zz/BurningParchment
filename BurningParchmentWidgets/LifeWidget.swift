// LifeWidget.swift
// 남은 인생 홈 화면 위젯 — 기대 수명까지 양피지 한 장이 탄다. Pro 기능이다.

import SwiftUI
import WidgetKit

// MARK: - Entry

struct LifeEntry: TimelineEntry {
    let date: Date
    let data: LifeWidgetData

    static let sample = LifeEntry(date: .now, data: LifeWidgetData(
        span: LifeSpan(birthday: Calendar.current.date(byAdding: .month, value: -365, to: .now) ?? .now, expectancy: 83),
        isPro: true))
}

// MARK: - Provider

struct LifeProvider: TimelineProvider {
    func placeholder(in context: Context) -> LifeEntry { .sample }

    func getSnapshot(in context: Context, completion: @escaping (LifeEntry) -> Void) {
        // 위젯 고르기 화면에서는 잠금이나 빈 상태 대신 어떤 위젯인지 보여 준다
        completion(context.isPreview ? .sample : LifeEntry(date: .now, data: .load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<LifeEntry>) -> Void) {
        let now = Date()
        let data = LifeWidgetData.load()
        let calendar = Calendar.current
        // 하루에 한 번이면 충분하다
        let midnights = (1...7).compactMap { calendar.date(byAdding: .day, value: $0, to: calendar.startOfDay(for: now)) }
        completion(Timeline(entries: ([now] + midnights).map { LifeEntry(date: $0, data: data) }, policy: .atEnd))
    }
}

// MARK: - View

struct LifeWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: LifeEntry

    var body: some View {
        if !entry.data.isPro {
            notice("Pro에서 열려요", symbol: "lock.fill")
                .widgetURL(LifeWidgetData.Link.plans.url)
        } else if let span = entry.data.span {
            burning(span)
        } else {
            notice("눌러서 나이를 넣어 주세요", symbol: "hourglass")
                .widgetURL(LifeWidgetData.Link.input.url)
        }
    }

    @ViewBuilder
    private func burning(_ span: LifeSpan) -> some View {
        let progress = span.progress(at: entry.date)
        if family == .systemSmall {
            VStack(spacing: 6) {
                MiniParchmentView(progress: progress)
                remaining(span, style: .abbreviated)
                title
            }
        } else {
            HStack(spacing: 16) {
                MiniParchmentView(progress: progress)
                    .aspectRatio(MiniParchmentView.aspectRatio, contentMode: .fit)
                VStack(alignment: .leading, spacing: 6) {
                    title
                    remaining(span, style: .full)
                    if progress < 1 {
                        Text("삶의 \(span.burnedPercent(at: entry.date))%가 탔어요")
                            .font(.system(.body, design: .serif))
                            .foregroundColor(.gray)
                            .lineLimit(2)
                            .minimumScaleFactor(0.7)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var title: some View {
        Text("남은 인생")
            .font(.system(.body, design: .serif))
            .foregroundColor(.gray)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }

    private func remaining(_ span: LifeSpan, style: DateComponentsFormatter.UnitsStyle) -> some View {
        Group {
            if span.progress(at: entry.date) < 1 {
                Text(span.remainingText(at: entry.date, style: style))
            } else {
                Text("이제부터는 모두 덤이에요")
            }
        }
        .font(.system(.title3, design: .serif).weight(.semibold))
        .foregroundColor(.orange)
        .multilineTextAlignment(family == .systemSmall ? .center : .leading)
        .lineLimit(family == .systemSmall ? 1 : 2)
        .minimumScaleFactor(0.6)
    }

    private func notice(_ text: LocalizedStringKey, symbol: String) -> some View {
        VStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundColor(.orange)
                .accessibilityHidden(true)
            title
            Text(text)
                .font(.system(.body, design: .serif))
                .foregroundColor(.white)
                .multilineTextAlignment(.center)
                .lineLimit(3)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Widget Configuration

struct LifeWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: LifeWidgetData.widgetKind, provider: LifeProvider()) { entry in
            LifeWidgetView(entry: entry)
                .containerBackground(Color(red: 0.08, green: 0.06, blue: 0.04), for: .widget)
        }
        .configurationDisplayName("남은 인생")
        .description("기대 수명까지 남은 시간")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
