// FireNotice.swift
// 취침 알림의 "불 끄기" — 앱을 열지 않고 알림에서 바로 끈다.

import UserNotifications

final class FireNotice: NSObject, UNUserNotificationCenterDelegate {
    static let shared = FireNotice()
    static let category = "bedtime.fire"
    private static let putOutAction = "putOut"

    /// 알림을 누르며 앱이 켜질 수도 있어서 실행하자마자 걸어 둔다
    func register() {
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        let action = UNNotificationAction(identifier: Self.putOutAction, title: String(localized: "불 끄기"),
                                          icon: UNNotificationActionIcon(systemImageName: "flame"))
        center.setNotificationCategories([
            UNNotificationCategory(identifier: Self.category, actions: [action], intentIdentifiers: []),
        ])
    }

    /// `@MainActor` 가 없으면 끝났다는 답이 메인 밖에서 나가 UIKit 이 앱을 멈춘다(알림을 누르면 꺼짐).
    @MainActor
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        guard response.actionIdentifier == Self.putOutAction else { return }
        await TonightFire.putOut()
    }
}
