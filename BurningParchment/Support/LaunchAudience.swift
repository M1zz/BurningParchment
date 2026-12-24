// LaunchAudience.swift
// 앱을 연 사람이 **처음 온 사람**인지 **쓰던 사람**인지 한 곳에서 가른다.
//
// 처음 온 사람에게는 안내(BurningOnboardingView)를 보여 준다. 쓰던 사람도 안내가 새로 바뀌면 한 번은 본다 —
// 이 앱이 무엇을 하는 앱인지 모르고 쓰는 사람이 많다. 안내를 본 사람에게는 그 뒤로 새 소식(WhatsNewView)만 한 번씩.
// 두 판단이 따로 놀면 양쪽을 다 받거나 다 못 받는 사람이 생긴다.
// 순수 함수라 시험(LaunchAudienceTests)이 같은 입력을 만들어 확인한다.

import Foundation

enum LaunchAudience: Equatable {
    /// 처음 받은 사람. 안내가 맞이한다.
    case newcomer
    /// 쓰던 사람인데 지금의 안내를 아직 못 봤다. 언제 열든 한 번 보여 준다.
    case returningNeedsOnboarding
    /// 쓰던 사람인데 이번 새 소식을 아직 못 봤다.
    case returningNeedsWhatsNew
    /// 쓰던 사람이고 새 소식도 봤다.
    case returning

    /// 안내를 끝까지 보거나 건너뛰었는가. 모두에게 다시 한 번 보여 줄 만큼 안내가 바뀌면 이름의 숫자를 올린다.
    /// (예전 이름 "hasCompletedOnboarding" 은 읽지 않는다 — 그래서 쓰던 사람도 새 안내를 본다)
    static let onboardingKey = "hasCompletedOnboarding.2"
    static let whatsNewKey = "lastSeenWhatsNewVersion"

    /// - Parameters:
    ///   - launchCount: 이번 실행까지 센 실행 횟수 (LeeoEngagement). 1 이면 첫 실행.
    ///   - hasCompletedOnboarding: 안내를 끝까지 보거나 건너뛰었는가
    ///   - lastSeenWhatsNew: 마지막으로 본 새 소식의 버전 (없으면 빈 문자열)
    static func resolve(launchCount: Int,
                        hasCompletedOnboarding: Bool,
                        lastSeenWhatsNew: String,
                        current: String = WhatsNewContent.version) -> LaunchAudience {
        if launchCount <= 1 { return .newcomer }
        if !hasCompletedOnboarding { return .returningNeedsOnboarding }
        return lastSeenWhatsNew == current ? .returning : .returningNeedsWhatsNew
    }

    var showsOnboarding: Bool { self == .newcomer || self == .returningNeedsOnboarding }
    var showsWhatsNew: Bool { self == .returningNeedsWhatsNew }
}
