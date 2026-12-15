import XCTest

/// 2. 데이터 저장 — 강제 종료(terminate) 후 다시 켠 화면에 그대로 남는가. 영어로 고정.
final class QAPersistenceTests: QABase {

    /// 스토어: "마지막에 쓴 템포와 박자를 기억합니다"
    func testTempoAndMeterSurviveRelaunch() {
        let app = launch()
        let start = bpm(app)
        let ups = start < 200 ? 7 : -7
        for _ in 0..<abs(ups) { app.buttons[ups > 0 ? "Increase tempo" : "Decrease tempo"].tap() }
        let want = start + ups
        XCTAssertEqual(bpm(app), want)
        let meter = app.buttons["3 beats"].isSelected ? "5 beats" : "3 beats"
        app.buttons[meter].tap()
        sleep(1)
        relaunch(app)
        XCTAssertEqual(bpm(app), want, "템포 \(want) 로 바꾸고 다시 켰더니 \(bpm(app))")
        XCTAssertTrue(app.buttons[meter].isSelected, "\(meter) 로 바꾸고 다시 켰더니 선택이 풀림")
        app.buttons["4 beats"].tap()
    }

    func testSubdivisionAndViewSurviveRelaunch() {
        let app = launch()
        app.buttons["Triplets"].tap()
        for _ in 0..<3 where !app.buttons["Switch to ring sweep view"].exists {
            app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Switch to'")).firstMatch.tap()
        }
        sleep(1)
        relaunch(app)
        let sub = app.buttons["Triplets"].isSelected
        let view = app.buttons["Switch to ring sweep view"].exists
        app.buttons["Quarter notes"].tap()
        for _ in 0..<3 where !app.buttons["Switch to orbit view"].exists {
            app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Switch to'")).firstMatch.tap()
        }
        XCTAssertTrue(sub, "셋잇단으로 바꾸고 다시 켰더니 선택이 풀림")
        XCTAssertTrue(view, "orbit 화면으로 바꾸고 다시 켰더니 다른 화면")
    }

    func testAccentCellSurvivesRelaunch() {
        let app = launch()
        app.buttons["4 beats"].tap()
        openFromCommands(app, "Open accent editor")
        XCTAssertTrue(app.navigationBars["Accents"].waitForExistence(timeout: 5))
        app.navigationBars["Accents"].buttons["Reset"].tap()
        cell(app, beat: 3).tap(); cell(app, beat: 3).tap()   // 3박을 두 칸 넘겨 둔다
        let want = cell(app, beat: 3).value as? String
        app.navigationBars["Accents"].buttons["Done"].tap()
        sleep(1)
        relaunch(app)
        openFromCommands(app, "Open accent editor")
        XCTAssertTrue(app.navigationBars["Accents"].waitForExistence(timeout: 5))
        let got = cell(app, beat: 3).value as? String
        app.navigationBars["Accents"].buttons["Reset"].tap()
        app.navigationBars["Accents"].buttons["Done"].tap()
        XCTAssertEqual(got, want, "악센트 3박을 '\(want ?? "")' 로 바꾸고 다시 켰더니 '\(got ?? "")'")
    }

    func testAccentPresetSurvivesRelaunch() {
        let app = launch()
        openFromCommands(app, "Open accent editor")
        XCTAssertTrue(app.navigationBars["Accents"].waitForExistence(timeout: 5))
        let name = "Keep\(Int(Date().timeIntervalSince1970) % 100000)"
        app.buttons["Save current pattern…"].tap()
        XCTAssertTrue(app.textFields.firstMatch.waitForExistence(timeout: 5))
        app.textFields.firstMatch.typeText(name)
        app.buttons.matching(NSPredicate(format: "label IN {'Save', 'OK'}")).firstMatch.tap()
        XCTAssertTrue(app.staticTexts[name].waitForExistence(timeout: 5), "저장 직후 목록에 없음")
        app.navigationBars["Accents"].buttons["Done"].tap()
        sleep(1)
        relaunch(app)
        openFromCommands(app, "Open accent editor")
        XCTAssertTrue(app.navigationBars["Accents"].waitForExistence(timeout: 5))
        let found = app.staticTexts[name].waitForExistence(timeout: 3)
        if found { deletePreset(app, name) }
        XCTAssertTrue(found, "프리셋 '\(name)' 을 저장하고 다시 켰더니 목록에 없다")
    }

    func testPresetDeleteSurvivesRelaunch() {
        let app = launch()
        openFromCommands(app, "Open accent editor")
        XCTAssertTrue(app.navigationBars["Accents"].waitForExistence(timeout: 5))
        let name = "Del\(Int(Date().timeIntervalSince1970) % 100000)"
        app.buttons["Save current pattern…"].tap()
        XCTAssertTrue(app.textFields.firstMatch.waitForExistence(timeout: 5))
        app.textFields.firstMatch.typeText(name)
        app.buttons.matching(NSPredicate(format: "label IN {'Save', 'OK'}")).firstMatch.tap()
        XCTAssertTrue(app.staticTexts[name].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Delete preset \(name)"].exists, "프리셋 지우기 버튼이 없다")
        deletePreset(app, name)
        XCTAssertFalse(app.staticTexts[name].waitForExistence(timeout: 2), "지웠는데 목록에 남음")
        app.navigationBars["Accents"].buttons["Done"].tap()
        sleep(1)
        relaunch(app)
        openFromCommands(app, "Open accent editor")
        XCTAssertTrue(app.navigationBars["Accents"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts[name].waitForExistence(timeout: 2), "지운 프리셋 '\(name)' 이 다시 켜니 돌아왔다")
    }

    func testPracticeModeSettingSurvivesRelaunch() {
        let app = launch()
        openFromCommands(app, "Open practice mode")
        XCTAssertTrue(app.navigationBars["Practice"].waitForExistence(timeout: 5))
        let target = app.buttons["Up to 160 BPM, Increment"].exists ? app.buttons["Up to 160 BPM, Increment"]
            : app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Up to' AND label ENDSWITH 'Increment'")).firstMatch
        target.tap()
        let label = app.steppers.matching(NSPredicate(format: "label BEGINSWITH 'Up to'")).firstMatch.label
        let want = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Up to' AND label ENDSWITH 'Increment'")).firstMatch.label
        app.navigationBars["Practice"].buttons["Done"].tap()
        sleep(1)
        relaunch(app)
        openFromCommands(app, "Open practice mode")
        XCTAssertTrue(app.navigationBars["Practice"].waitForExistence(timeout: 5))
        let got = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Up to' AND label ENDSWITH 'Increment'")).firstMatch.label
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Up to' AND label ENDSWITH 'Decrement'")).firstMatch.tap()
        app.navigationBars["Practice"].buttons["Done"].tap()
        _ = label
        XCTAssertEqual(got, want, "연습 모드 목표 템포를 바꾸고 다시 켰더니 돌아감")
    }

    func testSettingsToggleSurvivesRelaunch() {
        let app = launch()
        app.buttons["Settings"].tap()
        let sw = app.switches["Share anonymous usage statistics"]
        scrollTo(app, sw)
        XCTAssertTrue(sw.exists)
        let before = sw.value as? String
        sw.switches.firstMatch.tap()
        let want = sw.value as? String
        XCTAssertNotEqual(before, want, "스위치를 눌렀는데 값이 그대로")
        sleep(1)
        relaunch(app)
        app.buttons["Settings"].tap()
        scrollTo(app, sw)
        let got = sw.value as? String
        if got != before { sw.switches.firstMatch.tap() } // 원래대로
        XCTAssertEqual(got, want, "설정 스위치를 바꾸고 다시 켰더니 돌아감")
    }

    /// 휴지통 → (확인 창이 있으면) 지우기.
    private func deletePreset(_ app: XCUIApplication, _ name: String) {
        let b = app.buttons["Delete preset \(name)"]
        scrollTo(app, b)
        b.tap()
        let confirm = app.buttons.matching(NSPredicate(format: "label == 'Delete'")).firstMatch
        if confirm.waitForExistence(timeout: 2) { confirm.tap() }
    }

    /// 앞선 QA 실행이 남긴 프리셋 정리(판정 없음).
    func testZZCleanupQAPresets() {
        let app = launch()
        openFromCommands(app, "Open accent editor")
        XCTAssertTrue(app.navigationBars["Accents"].waitForExistence(timeout: 5))
        let q = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Delete preset QA' OR label BEGINSWITH 'Delete preset Keep' OR label BEGINSWITH 'Delete preset Del'"))
        for _ in 0..<10 where q.count > 0 {
            q.firstMatch.tap()
            let confirm = app.buttons.matching(NSPredicate(format: "label == 'Delete'")).firstMatch
            if confirm.waitForExistence(timeout: 2) { confirm.tap() }
            sleep(1)
        }
    }
}
