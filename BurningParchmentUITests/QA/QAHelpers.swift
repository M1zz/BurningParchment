// QA 공용 도구: 언어 고정 실행, 화면 계층 출력, 스크린샷 첨부.
import XCTest

enum QALang {
    case ko, en
    var args: [String] {
        switch self {
        case .ko: return ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
        case .en: return ["-AppleLanguages", "(en-US)", "-AppleLocale", "en_US"]
        }
    }
}

extension XCTestCase {
    func qaLaunch(_ lang: QALang = .ko, onboarding: Bool = false, extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = lang.args + ["-skipNotifications", "YES", "-hideTips", "YES"] + extra
        if onboarding { app.launchArguments += ["-skipOnboarding", "YES", "-showOnboarding", "YES"] }
        else { app.launchArguments += ["-skipOnboarding", "YES"] }
        app.launch()
        return app
    }

    func qaDump(_ app: XCUIApplication, _ name: String) {
        print("QADUMP-BEGIN \(name)\n\(app.debugDescription)\nQADUMP-END \(name)")
    }

    func qaShot(_ app: XCUIApplication, _ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }
}

extension XCTestCase {
    /// 메인 화면에서 제목(예: "남은 시간")이 나올 때까지 왼쪽으로 한 장씩 넘긴다.
    @discardableResult
    func qaGoToPage(_ app: XCUIApplication, title: String, maxSwipes: Int = 8) -> Bool {
        for _ in 0...maxSwipes {
            let t = app.staticTexts.matching(NSPredicate(format: "label == %@ AND value BEGINSWITH %@", title, "페이지")).firstMatch
            if t.exists { return true }
            app.swipeLeft()
            sleep(2)
        }
        return false
    }

    func qaRelaunch(_ app: XCUIApplication, _ lang: QALang = .ko) -> XCUIApplication {
        app.terminate()
        return qaLaunch(lang)
    }

    func qaText(_ app: XCUIApplication, contains s: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", s)).firstMatch
    }
}
