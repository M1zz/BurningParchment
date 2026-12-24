// BurningParchmentWidgetsBundle.swift
// 위젯 번들 (일간 / 주간 / 월간 / 연간 / 데드라인 / 남은 인생 / 잠금 화면 / 실시간 현황)

import SwiftUI
import WidgetKit

@main
struct BurningParchmentWidgetsBundle: WidgetBundle {
    var body: some Widget {
        BedtimeHomeWidget()
        WeeklyParchmentWidget()
        MonthlyParchmentWidget()
        YearlyParchmentWidget()
        DeadlineWidget()
        LifeWidget()
        BedtimeLockScreenWidget()
        BedtimeLiveActivity()
    }
}
