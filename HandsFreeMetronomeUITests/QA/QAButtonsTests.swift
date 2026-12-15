import XCTest

/// 4. 버튼 — 눌러서 반응이 있는가, 돌아올 길이 있는가, 죽지 않는가. 영어로 고정.
/// 결제 확정 · 바깥 링크는 누르지 않고 있는지만 본다.
final class QAButtonsTests: QABase {

    /// 설정의 안쪽 화면들: 누르면 새 화면/시트가 뜨고, 닫으면 설정으로 돌아온다.
    func testSettingsRowsOpenAndReturn() {
        let rows = ["Siri & Shortcuts", "Backup & Restore", "Coming Features", "What’s new", "Gift Pro"]
        var problems: [String] = []
        for row in rows {
            let app = launch()
            app.buttons["Settings"].tap()
            XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
            let b = app.buttons[row]
            scrollTo(app, b)
            guard b.exists else { problems.append("\(row): 설정에 없음"); app.terminate(); continue }
            b.tap(); sleep(2)
            let moved = !app.navigationBars["Settings"].exists || !b.isHittable
                || app.sheets.count > 0 || app.navigationBars.count > 1
            dump(app, "row-\(row)")
            shot(app, "row-\(row)")
            if !moved { problems.append("\(row): 눌러도 아무 화면이 뜨지 않음") }
            XCTAssertEqual(app.state, .runningForeground, "\(row) 를 눌렀더니 앱이 내려감")
            // 돌아가기: 뒤로 → 완료 → 아래로 밀기
            let back = app.navigationBars.buttons.element(boundBy: 0)
            if back.exists && back.isHittable && back.label != "Done" { back.tap() }
            else if app.buttons["Done"].exists { app.buttons["Done"].firstMatch.tap() }
            else if app.buttons["Close"].exists { app.buttons["Close"].firstMatch.tap() }
            else { app.swipeDown(velocity: .fast) }
            sleep(1)
            if !(app.navigationBars["Settings"].exists || startButton(app).isHittable) {
                problems.append("\(row): 돌아올 길을 못 찾음(뒤로 · 완료 · 아래로 밀기)")
                shot(app, "deadend-\(row)")
            }
            app.terminate()
        }
        XCTAssertTrue(problems.isEmpty, problems.joined(separator: "\n"))
    }

    /// 소개 다시 보기 → 소개가 처음부터 뜨고, 끝내면 메인.
    func testShowIntroductionAgain() {
        let app = launch()
        app.buttons["Settings"].tap()
        let b = app.buttons["Show the introduction again"]
        scrollTo(app, b)
        b.tap()
        let skip = app.buttons["Skip"]
        XCTAssertTrue(skip.waitForExistence(timeout: 5) || app.buttons["Next"].waitForExistence(timeout: 2), "소개가 다시 뜨지 않음")
        if skip.exists { skip.tap() }
        sleep(1)
        if app.navigationBars["Settings"].exists { app.navigationBars["Settings"].buttons["Done"].tap() }
        XCTAssertTrue(startButton(app).waitForExistence(timeout: 5), "소개를 건너뛰었는데 메인으로 못 돌아옴")
    }

    /// 바깥으로 나가는 · 결제로 가는 줄은 있는지만 본다(누르지 않음).
    func testExternalAndPurchaseRowsPresent() {
        let app = launch()
        app.buttons["Settings"].tap()
        for row in ["Support the Developer, Nothing changes in the app, it helps polish it further",
                    "Send Feedback", "Write a Review"] {
            let b = app.buttons[row]
            scrollTo(app, b)
            XCTAssertTrue(b.exists && b.isEnabled, "\(row) 줄이 없거나 꺼져 있음")
        }
        for t in ["Privacy Policy", "Support"] {
            let e = app.staticTexts[t].firstMatch
            scrollTo(app, e)
            XCTAssertTrue(e.exists, "\(t) 줄이 없음")
        }
    }

    /// Listen 버튼: 앱 마이크가 꺼진(iOS 음성 제어) 모드에서 눌러도 죽지 않고 무슨 일이 일어나는지.
    func testListenButtonInVoiceControlMode() {
        let app = launch()
        let listen = app.buttons["Listen for voice"]
        XCTAssertTrue(listen.exists)
        listen.tap(); sleep(2)
        dump(app, "after-listen")
        shot(app, "after-listen")
        XCTAssertEqual(app.state, .runningForeground, "Listen 을 눌렀더니 앱이 내려감")
        // 알림창이 뜨면 닫는다(허용은 누르지 않음)
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        if springboard.alerts.firstMatch.waitForExistence(timeout: 1) {
            print("QA-LISTEN system alert: \(springboard.alerts.firstMatch.label)")
        }
        if app.alerts.firstMatch.exists { print("QA-LISTEN app alert: \(app.alerts.firstMatch.label)") }
    }

    /// 튜너의 기준음 −/+ 가 실제로 기준음을 바꾸는가.
    func testTunerReferencePitchButtons() {
        let app = launch()
        openFromCommands(app, "Open tuner")
        XCTAssertTrue(app.staticTexts["Tuner"].waitForExistence(timeout: 5))
        app.buttons["Add"].tap()
        let up = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'A4 ='")).firstMatch.label
        app.buttons["Remove"].tap()
        let back = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'A4 ='")).firstMatch.label
        XCTAssertNotEqual(up, "A4 = 440 Hz", "기준음 + 를 눌렀는데 그대로")
        XCTAssertEqual(back, "A4 = 440 Hz", "− 로 되돌렸는데 440 이 아님: \(back)")
        app.buttons["Back to metronome"].tap()
    }
}
