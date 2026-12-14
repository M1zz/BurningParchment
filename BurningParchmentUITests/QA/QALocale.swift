// 다국어: ko · en-US 로 켜서 주요 화면을 돌며 ① 번역 안 된 글(en 에 한글) ② 키 이름이 그대로 보이는 글 을 모은다.
// 문구가 아니라 자리 · 종류 · 식별자로 돈다(도구 막대 단추는 SF Symbol 식별자, 설정 줄은 순서).
import XCTest

final class QALocale: XCTestCase {
    override func setUp() { continueAfterFailure = true }

    private func labels(_ app: XCUIApplication) -> [String] {
        let d = app.debugDescription
        let re = try! NSRegularExpression(pattern: "^\\s*(\\w+),.*?label: '((?:[^']|'(?!,|$))*)'", options: [.anchorsMatchLines])
        var out: [String] = []
        for m in re.matches(in: d, range: NSRange(d.startIndex..., in: d)) {
            let type = String(d[Range(m.range(at: 1), in: d)!])
            if type == "Application" || type == "Key" { continue }
            out.append(String(d[Range(m.range(at: 2), in: d)!]))
        }
        return out
    }

    private func hasHangul(_ s: String) -> Bool { s.unicodeScalars.contains { (0xAC00...0xD7A3).contains($0.value) || (0x3131...0x318E).contains($0.value) } }
    private func looksLikeKey(_ s: String) -> Bool {
        s.range(of: "^[a-z][A-Za-z0-9]*([._][A-Za-z0-9]+)+$", options: .regularExpression) != nil
    }

    private var problems: [String] = []
    private func scan(_ app: XCUIApplication, _ screen: String, _ lang: QALang) {
        qaShot(app, "\(lang)-\(screen)")
        // 'QA' 로 시작하는 이름은 시험이 만든 사용자 데이터라 번역 대상이 아니다
        for l in labels(app) where !l.contains("QA") {
            if lang == .en && hasHangul(l) { problems.append("[\(screen)] 한글: \(l)") }
            if looksLikeKey(l) { problems.append("[\(screen)] 키 그대로: \(l)") }
        }
    }

    /// '한눈에 보기' 로 바꿔 둔 보기 방식은 다시 켜도 남는다(의도된 동작). 크게 보기로 되돌린다.
    private func normalView(_ app: XCUIApplication) {
        let large = app.buttons["rectangle.portrait"]
        if large.waitForExistence(timeout: 3) { large.tap(); sleep(1) }
    }

    private func tour(_ lang: QALang) {
        problems = []
        let app = qaLaunch(lang)
        normalView(app)
        let gear = app.buttons["gearshape.fill"]
        XCTAssertTrue(gear.waitForExistence(timeout: 10), "\(lang): 메인 화면이 뜨지 않는다")
        // 메인 장들
        for i in 1...7 {
            sleep(2)
            scan(app, "page\(i)", lang)
            app.swipeLeft()
        }
        // 한눈에 보기
        app.buttons["list.bullet"].tap(); sleep(2); scan(app, "overview", lang)
        normalView(app)
        app.terminate()
        let a2 = qaLaunch(lang)
        // 데드라인
        a2.buttons["flag.fill"].tap(); sleep(2); scan(a2, "deadlines", lang)
        a2.navigationBars.buttons.firstMatch.tap(); sleep(1)
        // 설정
        a2.buttons["gearshape.fill"].tap(); sleep(2); scan(a2, "settings", lang)
        a2.swipeUp(); sleep(1); scan(a2, "settings-bottom", lang)
        a2.swipeDown(); a2.swipeDown(); sleep(1)
        // 설정 안의 하위 화면: '매일 쓰는 것' 두 줄(페이지 · 화면과 불꽃) — 순서로 연다
        for (idx, name) in ["pages", "theme"].enumerated() {
            let target = idx == 0 ? a2.buttons.containing(.image, identifier: "rectangle.stack").firstMatch
                                  : a2.buttons.containing(.image, identifier: "flame").firstMatch
            if target.waitForExistence(timeout: 3) {
                target.tap(); sleep(2); scan(a2, "settings-\(name)", lang)
                a2.swipeUp(); sleep(1); scan(a2, "settings-\(name)-2", lang)
                a2.navigationBars.buttons.firstMatch.tap(); sleep(1)
            } else { problems.append("[settings] \(name) 줄을 못 찾음(시험 한계)") }
        }
        // 요금제 화면
        let plan = a2.buttons.containing(.image, identifier: "sparkles").firstMatch
        if plan.exists { plan.tap(); sleep(3); scan(a2, "paywall", lang); a2.swipeUp(); sleep(1); scan(a2, "paywall-2", lang) }
        a2.terminate()
        // 재 항아리: 도구 막대에서 식별자가 없는 단추(라벨이 언어마다 다름) — 한눈에 보기 오른쪽
        let a3 = qaLaunch(lang)
        normalView(a3)
        guard a3.buttons["list.bullet"].waitForExistence(timeout: 10) else { XCTFail("\(lang): 세 번째 실행에서 메인 화면이 안 뜬다"); return }
        let lb = a3.buttons["list.bullet"].frame
        let jarBtn = a3.buttons.allElementsBoundByIndex.first { abs($0.frame.minY - lb.minY) < 2 && $0.frame.minX > lb.maxX - 1 && $0.identifier.isEmpty }
        if let j = jarBtn {
            j.tap(); sleep(2); scan(a3, "ash-jar", lang)
            let write = a3.buttons["square.and.pencil"].firstMatch
            if write.exists { write.tap(); sleep(2); scan(a3, "ash-write", lang) }
        } else { problems.append("[ash-jar] 재 항아리 단추를 못 찾음(시험 한계)") }

        let report = problems.joined(separator: "\n")
        print("QALOCALE \(lang) BEGIN\n\(report)\nQALOCALE \(lang) END")
        let a = XCTAttachment(string: report); a.name = "problems-\(lang)"; a.lifetime = .keepAlways; add(a)
        XCTAssertTrue(problems.isEmpty, "\(lang): 번역 문제 \(problems.count)건\n\(report)")
    }

    func testTourKorean() { tour(.ko) }
    func testTourEnglish() { tour(.en) }
}
