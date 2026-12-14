// 핵심 기능 · 저장 (한국어 고정). 만든 것이 강제 종료 후 다시 켠 뒤에도 남는지 본다.
import XCTest

final class QACoreKO: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func uid() -> String { String(UUID().uuidString.prefix(4)) }

    private func openDeadlines(_ app: XCUIApplication) {
        let b = app.buttons["데드라인"].firstMatch
        XCTAssertTrue(b.waitForExistence(timeout: 10))
        b.tap()
        XCTAssertTrue(app.navigationBars["데드라인"].waitForExistence(timeout: 5))
    }

    /// 목록의 데드라인을 모두 지운다(상세 → 더 보기 → 삭제).
    private func deleteAllDeadlines(_ app: XCUIApplication) {
        for _ in 0..<5 {
            let rows = app.navigationBars["데드라인"].exists ? app.buttons.matching(NSPredicate(format: "label ENDSWITH %@", ", 남음")) : nil
            guard let row = rows?.firstMatch, row.exists else { return }
            row.tap(); sleep(2)
            let more = app.buttons["더 보기"].firstMatch
            XCTAssertTrue(more.waitForExistence(timeout: 5)); more.tap(); sleep(1)
            qaDump(app, "deadline-more")
            let del = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "삭제")).firstMatch
            XCTAssertTrue(del.waitForExistence(timeout: 3), "더 보기 메뉴에 삭제가 없다")
            del.tap(); sleep(1)
            qaDump(app, "deadline-confirm")
            // 확인 창의 삭제(메뉴의 trash 와 다른 것)
            let confirm = app.buttons.matching(NSPredicate(format: "label CONTAINS %@ AND identifier != %@", "삭제", "trash")).firstMatch
            if confirm.waitForExistence(timeout: 3) { confirm.tap() }
            sleep(2)
            qaDump(app, "deadline-after-delete")
        }
    }

    /// 데드라인을 더하면 목록과 '나의 목표' 장에 보이고, 다시 켜도 남는다. 지우면 다시 켜도 없다.
    func testDeadlineAddPersistDelete() {
        var app = qaLaunch(.ko)
        openDeadlines(app)
        deleteAllDeadlines(app)
        let name = "QA마감\(uid())"
        let emptyAdd = app.buttons["deadline.emptyAdd"]
        XCTAssertTrue(emptyAdd.waitForExistence(timeout: 5), "다 지운 뒤 빈 화면의 추가 단추가 없다")
        emptyAdd.tap()
        let title = app.textFields["deadline.title"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        title.tap(); title.typeText(name)
        app.navigationBars.buttons["추가"].tap()
        XCTAssertTrue(app.staticTexts[name].waitForExistence(timeout: 5))
        app.navigationBars["데드라인"].buttons["닫기"].tap()
        XCTAssertTrue(qaGoToPage(app, title: "나의 목표"), "데드라인이 있는데 '나의 목표' 장이 없다")
        XCTAssertTrue(qaText(app, contains: name).waitForExistence(timeout: 3), "'나의 목표' 장에 새 데드라인이 없다")

        app = qaRelaunch(app)
        openDeadlines(app)
        XCTAssertTrue(app.staticTexts[name].waitForExistence(timeout: 5), "다시 켠 뒤 데드라인이 사라졌다")

        deleteAllDeadlines(app)
        XCTAssertFalse(app.staticTexts[name].exists, "삭제했는데 목록에 남아 있다")
        app = qaRelaunch(app)
        openDeadlines(app)
        XCTAssertFalse(app.staticTexts[name].waitForExistence(timeout: 3), "삭제한 데드라인이 다시 켠 뒤 돌아왔다")
    }

    /// 취침 시간을 바꾸고 완료하면 메인 양피지의 끝 시각이 바뀌고, 다시 켜도 남는다. 취소하면 바뀌지 않는다.
    func testBedtimeChangePersistsAndCancelDiscards() {
        var app = qaLaunch(.ko)
        app.buttons["시간 설정"].tap()
        let bed = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "취침 시간,")).firstMatch
        XCTAssertTrue(bed.waitForExistence(timeout: 5)); bed.tap(); sleep(1)
        let midnight = app.buttons["취침 시간 오전 12시"].firstMatch
        XCTAssertTrue(midnight.waitForExistence(timeout: 3)); midnight.tap(); sleep(1)
        app.navigationBars["설정"].buttons["완료"].tap()
        let endLabel = app.staticTexts.matching(identifier: "period.rangeLabel").matching(NSPredicate(format: "label == %@", "오전 12:00")).firstMatch
        XCTAssertTrue(endLabel.waitForExistence(timeout: 5), "취침 시간을 오전 12시로 바꿨는데 오늘 양피지 끝 시각이 그대로다")

        app = qaRelaunch(app)
        XCTAssertTrue(app.staticTexts.matching(identifier: "period.rangeLabel").matching(NSPredicate(format: "label == %@", "오전 12:00")).firstMatch.waitForExistence(timeout: 8), "다시 켠 뒤 취침 시간이 되돌아갔다")

        // 취소: 오후 11시로 고른 뒤 취소하면 오전 12:00 이 남아야 한다
        app.buttons["시간 설정"].tap()
        let bed2 = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "취침 시간,")).firstMatch
        XCTAssertTrue(bed2.waitForExistence(timeout: 5)); bed2.tap(); sleep(1)
        app.buttons["취침 시간 오후 11시"].firstMatch.tap(); sleep(1)
        app.navigationBars["설정"].buttons["취소"].tap(); sleep(1)
        XCTAssertTrue(app.staticTexts.matching(identifier: "period.rangeLabel").matching(NSPredicate(format: "label == %@", "오전 12:00")).firstMatch.waitForExistence(timeout: 5), "취소했는데 취침 시간이 바뀌었다")

        // 원래대로 (오후 11시)
        app.buttons["시간 설정"].tap()
        bed2.tap(); sleep(1)
        app.buttons["취침 시간 오후 11시"].firstMatch.tap(); sleep(1)
        app.navigationBars["설정"].buttons["완료"].tap()
    }

    /// 화면 테마를 다크로 바꾸면 다시 켠 뒤에도 다크가 골라져 있다.
    func testThemePersists() {
        var app = qaLaunch(.ko)
        app.buttons["시간 설정"].tap()
        app.buttons["화면과 불꽃"].tap()
        let dark = app.buttons["다크"].firstMatch
        XCTAssertTrue(dark.waitForExistence(timeout: 5)); dark.tap(); sleep(1)
        XCTAssertTrue(dark.isSelected)
        app.navigationBars.buttons["설정"].firstMatch.tap(); sleep(1)
        app.navigationBars["설정"].buttons["완료"].tap(); sleep(1)
        app = qaRelaunch(app)
        app.buttons["시간 설정"].tap()
        app.buttons["화면과 불꽃"].tap()
        XCTAssertTrue(app.buttons["다크"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["다크"].firstMatch.isSelected, "다시 켠 뒤 화면 테마가 다크가 아니다")
        app.buttons["시스템 설정"].firstMatch.tap(); sleep(1)
        app.navigationBars.buttons["설정"].firstMatch.tap(); sleep(1)
        app.navigationBars["설정"].buttons["완료"].tap()
    }

    /// 회고 한 줄을 적고 닫으면(닫기는 '저장된다'고 약속한다) 재 항아리에 담기고, 다시 켠 뒤 회고 책에서 읽힌다.
    func testReflectionWritePersists() {
        var app = qaLaunch(.ko)
        let jar = app.buttons["재 항아리"].firstMatch
        XCTAssertTrue(jar.waitForExistence(timeout: 10)); jar.tap()
        let write = app.buttons["새 회고 적기"].firstMatch
        XCTAssertTrue(write.waitForExistence(timeout: 5)); write.tap(); sleep(2)
        let text = "QA회고\(uid())"
        // 본문 칸: 여러 줄 입력이라 TextView 또는 TextField 로 잡힌다
        let tv = app.textViews.firstMatch.exists ? app.textViews.firstMatch : app.textFields.firstMatch
        XCTAssertTrue(tv.waitForExistence(timeout: 5), "회고 본문 칸이 없다")
        tv.typeText(text)
        sleep(1)
        let next = app.buttons["다음"].firstMatch
        XCTAssertTrue(next.isEnabled, "글을 적었는데 '다음'이 눌리지 않는다")
        // 끝까지 '다음'을 눌러 본다
        for i in 0..<4 {
            qaDump(app, "reflect-step\(i)")
            let n = app.buttons["다음"].firstMatch
            if n.exists && n.isEnabled { n.tap(); sleep(2) } else { break }
        }
        qaDump(app, "reflect-end"); qaShot(app, "reflect-end")
        let done = app.buttons.matching(NSPredicate(format: "label IN %@", ["담기", "완료", "저장", "재 담기"])).firstMatch
        if done.exists { done.tap(); sleep(2) }
        let close = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "닫기")).firstMatch
        if close.exists { close.tap(); sleep(2) }
        qaDump(app, "reflect-after")
        XCTAssertFalse(app.staticTexts["아직 담긴 재가 없어요"].exists, "회고를 적었는데 항아리가 비어 있다")

        app = qaRelaunch(app)
        app.buttons["재 항아리"].firstMatch.tap(); sleep(2)
        app.buttons["회고 책으로 보기"].firstMatch.tap(); sleep(2)
        qaDump(app, "book")
        XCTAssertTrue(qaText(app, contains: text).waitForExistence(timeout: 5), "다시 켠 뒤 회고 책에 적은 회고가 없다")
    }
}
