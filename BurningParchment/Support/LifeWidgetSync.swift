// LifeWidgetSync.swift
// 남은 인생 위젯에 나이와 요금제를 건네고, 위젯을 누르면 나이 넣기나 요금제를 연다.

import SwiftUI
import WidgetKit

extension View {
    /// 루트 화면에 한 번 붙인다.
    func lifeWidgetSync() -> some View { modifier(LifeWidgetSync()) }
}

private struct LifeWidgetSync: ViewModifier {
    @EnvironmentObject private var storeManager: StoreManager
    @AppStorage(LifeSettings.birthdayKey) private var birthdayStamp: Double = 0
    @AppStorage(LifeSettings.expectancyKey) private var expectancy: Int = LifeSettings.defaultExpectancy
    @State private var link: LifeWidgetData.Link?

    private var data: LifeWidgetData {
        LifeWidgetData(span: birthdayStamp == 0 ? nil : LifeSpan(birthday: Date(timeIntervalSince1970: birthdayStamp),
                                                                 expectancy: expectancy),
                       isPro: storeManager.isPro)
    }

    func body(content: Content) -> some View {
        content
            .onChange(of: data, initial: true) { _, data in
                guard data != LifeWidgetData.load() else { return }
                data.save()
                WidgetCenter.shared.reloadTimelines(ofKind: LifeWidgetData.widgetKind)
            }
            .onOpenURL { url in
                if let opened = LifeWidgetData.Link(url) { link = opened }
            }
            .sheet(item: $link) { link in
                switch link {
                case .input: LifeInputSheet()
                case .plans: PaywallView(reason: .lifeWidget, start: .pro).environmentObject(storeManager)
                }
            }
    }
}
