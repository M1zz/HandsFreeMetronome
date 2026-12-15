import XCTest

/// 1. 핵심 기능 끝까지 — 스토어 설명이 "할 수 있다" 고 한 일. 영어로 고정.
final class QACoreTests: QABase {

    func testStartAndStopClick() {
        let app = launch()
        app.buttons["Start metronome"].tap()
        XCTAssertTrue(app.buttons["Stop metronome"].waitForExistence(timeout: 5), "시작했는데 멈춤 버튼이 없다")
        sleep(2)
        app.buttons["Stop metronome"].tap()
        XCTAssertTrue(app.buttons["Start metronome"].waitForExistence(timeout: 5), "멈췄는데 시작 버튼으로 돌아오지 않는다")
    }

    func testTempoPlusMinusChangesBPM() {
        let app = launch()
        let before = bpm(app)
        app.buttons["Increase tempo"].tap()
        app.buttons["Increase tempo"].tap()
        XCTAssertEqual(bpm(app), before + 2, "+ 두 번 뒤 템포")
        app.buttons["Decrease tempo"].tap()
        XCTAssertEqual(bpm(app), before + 1, "− 한 번 뒤 템포")
        XCTAssertTrue(app.staticTexts["\(before + 1) BPM"].exists, "큰 숫자 아래 BPM 표시가 따라오지 않는다")
    }

    func testMeterOneToEight() {
        let app = launch()
        for n in [3, 7, 1, 8, 4] {
            let b = app.buttons[n == 1 ? "1 beat" : "\(n) beats"]
            b.tap()
            XCTAssertTrue(b.isSelected, "\(n)박을 눌렀는데 선택되지 않음")
            let others = app.buttons.matching(NSPredicate(format: "label ENDSWITH ' beats' OR label == '1 beat'"))
                .allElementsBoundByIndex.filter { $0.isSelected }
            XCTAssertEqual(others.count, 1, "박 선택이 하나가 아니다")
        }
    }

    func testSubdivisions() {
        let app = launch()
        for name in ["Eighth notes", "Triplets", "Sixteenth notes", "Quarter notes"] {
            app.buttons[name].tap()
            XCTAssertTrue(app.buttons[name].isSelected, "\(name) 를 눌렀는데 선택되지 않음")
        }
    }

    func testThreeBeatViewsCycle() {
        let app = launch()
        // bounce → orbit → ring → bounce
        let toOrbit = app.buttons["Switch to orbit view"]
        if !toOrbit.exists { // 앞선 상태가 다른 화면이면 bounce 까지 돌린다
            for _ in 0..<3 where !toOrbit.exists {
                app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Switch to'")).firstMatch.tap()
            }
        }
        XCTAssertTrue(toOrbit.exists)
        toOrbit.tap()
        XCTAssertTrue(app.buttons["Switch to ring sweep view"].waitForExistence(timeout: 3), "orbit 화면으로 바뀌지 않음")
        app.buttons["Switch to ring sweep view"].tap()
        let back = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Switch to' AND NOT (label CONTAINS 'ring')")).firstMatch
        XCTAssertTrue(back.waitForExistence(timeout: 3), "ring 화면으로 바뀌지 않음")
        back.tap()
        XCTAssertTrue(toOrbit.waitForExistence(timeout: 3), "세 화면을 돌고 bounce 로 돌아오지 않음")
    }

    /// 큰 숫자를 박자에 맞춰 두드리면 템포가 잡힌다 — 멈춘 상태와 연주 중 둘 다.
    func testTapTempoSetsBPMFromTaps() {
        let app = launch()
        app.sliders.firstMatch.adjust(toNormalizedSliderPosition: 0.9)
        let before = bpm(app)
        let big = app.buttons.matching(identifier: "Tempo").firstMatch
        let center = big.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let t0 = Date()
        for _ in 0..<6 { center.tap() }
        let interval = Date().timeIntervalSince(t0) / 5
        sleep(1)
        let stopped = bpm(app)
        app.buttons["Start metronome"].tap()
        for _ in 0..<6 { center.tap() }
        sleep(1)
        let playing = bpm(app)
        shot(app, "tap-tempo-after")
        app.buttons["Stop metronome"].tap()
        // 정리: 100 근처로
        app.sliders.firstMatch.adjust(toNormalizedSliderPosition: 0.3)
        print("QA-TAPTEMPO interval=\(interval) before=\(before) stopped=\(stopped) playing=\(playing)")
        XCTAssertTrue(stopped != before || playing != before,
                      "큰 숫자를 약 \(Int(60 / interval)) BPM 간격으로 6번씩(멈춤 · 연주 중) 두드렸는데 템포가 \(before) 그대로")
    }

    func testPracticeTimerTurnsOnAndShowsOnMain() {
        let app = launch()
        app.buttons.matching(identifier: "Practice timer").firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Practice timer"].waitForExistence(timeout: 5))
        let sw = app.switches["Practice timer"]
        if (sw.value as? String) == "1" { sw.switches.firstMatch.tap() } // 꺼진 상태에서 시작
        app.buttons["10 min"].tap()
        if (sw.value as? String) != "1" { sw.switches.firstMatch.tap() }
        XCTAssertEqual(sw.value as? String, "1", "타이머를 켰는데 스위치가 꺼져 있다")
        app.navigationBars["Practice timer"].buttons["Done"].tap()
        let row = app.buttons.matching(identifier: "Practice timer").firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 3))
        let v = (row.value as? String) ?? ""
        XCTAssertFalse(v == "Off", "타이머를 켰는데 메인 줄이 아직 Off")
        XCTAssertTrue(v.contains("10"), "10분을 골랐는데 메인 줄 값이 '\(v)'")
        // 정리
        row.tap()
        if (sw.waitForExistence(timeout: 3)), (sw.value as? String) == "1" { sw.switches.firstMatch.tap() }
        app.navigationBars["Practice timer"].buttons["Done"].tap()
    }

    /// Pro 연습 모드: 4마디마다 +5 — 100 BPM 4/4 이면 약 10초 뒤 105 가 되어야 한다.
    func testPracticeModeRaisesTempoWhilePlaying() {
        let app = launch()
        app.buttons["4 beats"].tap()
        app.buttons["Quarter notes"].tap()
        openFromCommands(app, "Open practice mode")
        XCTAssertTrue(app.navigationBars["Practice"].waitForExistence(timeout: 5), "연습 모드 화면이 열리지 않음")
        let sw = app.switches["Practice mode"]
        if (sw.value as? String) != "1" { sw.switches.firstMatch.tap() }
        XCTAssertEqual(sw.value as? String, "1")
        app.navigationBars["Practice"].buttons["Done"].tap()
        // 명령 목록이 남아 있으면 닫는다
        if app.navigationBars["Voice Commands"].waitForExistence(timeout: 2) {
            app.navigationBars["Voice Commands"].buttons["Done"].tap()
        }
        XCTAssertTrue(app.buttons["Start metronome"].waitForExistence(timeout: 5))
        let start = bpm(app)
        app.buttons["Start metronome"].tap()
        let deadline = Date().addingTimeInterval(30)
        var now = start
        while Date() < deadline { sleep(2); now = bpm(app); if now > start { break } }
        shot(app, "practice-mode-running")
        if app.buttons["Stop metronome"].exists { app.buttons["Stop metronome"].tap() }
        // 정리: 연습 모드 끄기
        openFromCommands(app, "Open practice mode")
        if sw.waitForExistence(timeout: 5), (sw.value as? String) == "1" { sw.switches.firstMatch.tap() }
        app.navigationBars["Practice"].buttons["Done"].tap()
        XCTAssertGreaterThan(now, start, "연습 모드를 켜고 30초 연주했는데 템포가 \(start) 에서 오르지 않음")
    }

    func testAccentEditorCyclesHighLowSilent() {
        let app = launch()
        app.buttons["4 beats"].tap()
        openAccentsByDoubleTap(app)
        XCTAssertTrue(app.navigationBars["Accents"].waitForExistence(timeout: 5), "음표 카드를 두 번 눌렀는데 악센트 편집이 안 열림")
        app.navigationBars["Accents"].buttons["Reset"].tap()
        let c = cell(app, beat: 2)
        let v0 = c.value as? String
        c.tap(); let v1 = c.value as? String
        c.tap(); let v2 = c.value as? String
        c.tap(); let v3 = c.value as? String
        XCTAssertEqual(Set([v0, v1, v2]).count, 3, "칸을 눌러도 high → low → silent 로 바뀌지 않음: \(String(describing: [v0, v1, v2]))")
        XCTAssertEqual(v3, v0, "세 번 누르면 처음 값으로 돌아와야 함")
        XCTAssertTrue((v2 ?? "").localizedCaseInsensitiveContains("silent") || (v2 ?? "").localizedCaseInsensitiveContains("mute"),
                      "세 번째 상태가 소리 없음이 아님: \(v2 ?? "nil")")
        app.navigationBars["Accents"].buttons["Done"].tap()
    }

    func testAccentPresetCanBeSaved() {
        let app = launch()
        openFromCommands(app, "Open accent editor")
        XCTAssertTrue(app.navigationBars["Accents"].waitForExistence(timeout: 5))
        let name = "QA\(Int(Date().timeIntervalSince1970) % 100000)"
        app.buttons["Save current pattern…"].tap()
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5), "프리셋 이름 칸이 안 뜸")
        dump(app, "preset-save")
        field.typeText(name)
        let save = app.buttons.matching(NSPredicate(format: "label IN {'Save', 'OK'}")).firstMatch
        XCTAssertTrue(save.exists, "저장 버튼을 못 찾음")
        save.tap()
        XCTAssertTrue(app.staticTexts[name].waitForExistence(timeout: 5) || app.buttons.containing(.staticText, identifier: name).firstMatch.exists,
                      "저장한 프리셋 '\(name)' 이 목록에 없다")
        print("QA-PRESET-NAME \(name)")
    }

    func testTunerOpensAndReturns() {
        let app = launch()
        openFromCommands(app, "Open tuner")
        XCTAssertTrue(app.staticTexts["Tuner"].waitForExistence(timeout: 5), "튜너가 열리지 않음")
        XCTAssertTrue(app.staticTexts["A4 = 440 Hz"].exists || app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Hz'")).firstMatch.exists)
        app.buttons["Back to metronome"].tap()
        XCTAssertTrue(app.buttons["Start metronome"].waitForExistence(timeout: 5)
                      || app.navigationBars["Voice Commands"].exists, "튜너에서 돌아오지 못함")
    }

    func testHelpOverlayOpensAndCloses() {
        let app = launch()
        app.buttons["Help"].tap()
        XCTAssertTrue(app.buttons["All commands"].waitForExistence(timeout: 5))
        app.buttons["Dismiss help"].tap()
        XCTAssertFalse(app.buttons["All commands"].waitForExistence(timeout: 2), "도움말이 닫히지 않음")
        XCTAssertTrue(app.buttons["Start metronome"].isHittable)
    }

    func testTimingCheckInOrbitShowsCounters() {
        let app = launch()
        for _ in 0..<3 where !app.buttons["Switch to ring sweep view"].exists {
            app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Switch to'")).firstMatch.tap()
        }
        XCTAssertTrue(app.buttons["Switch to ring sweep view"].exists, "orbit 화면으로 못 감")
        app.buttons["Start metronome"].tap()
        sleep(1)
        // 링 = 'Beat 1 of 4, …' 로 읽히는 박 카드
        let ring = app.otherElements.matching(NSPredicate(format: "label BEGINSWITH 'Beat '")).firstMatch
        XCTAssertTrue(ring.exists, "orbit 링을 못 찾음")
        for _ in 0..<5 { ring.tap(); usleep(300_000) }
        sleep(1)
        dump(app, "timing-check")
        shot(app, "timing-check")
        let tally = (ring.value as? String) ?? ""
        let n = tally.localizedCaseInsensitiveContains("perfect") || tally.localizedCaseInsensitiveContains("good")
            || tally.localizedCaseInsensitiveContains("bad") ? 1 : 0
        app.buttons["Stop metronome"].tap()
        // 정리: bounce 로
        for _ in 0..<3 where !app.buttons["Switch to orbit view"].exists {
            app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Switch to'")).firstMatch.tap()
        }
        XCTAssertGreaterThan(n, 0, "orbit 에서 연주 중 링을 두드렸는데 Perfect/Good/Bad 표시가 없다")
    }
}
