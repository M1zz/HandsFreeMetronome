import XCTest

/// QA 공통: 실행 · 화면 남기기 · 자주 쓰는 길.
class QABase: XCTestCase {

    override func setUp() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
    }

    /// 앱 마이크는 끄고(-usesVoiceControl YES) 팁은 숨긴다 — 기존 화면 테스트와 같은 실행 인자.
    func launch(lang: String = "en", locale: String = "en_US", _ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(\(lang))", "-AppleLocale", locale,
                               "-usesVoiceControl", "YES", "-uitest-notips"] + extra
        app.launch()
        XCTAssertTrue(startButton(app).waitForExistence(timeout: 15), "메인 화면이 뜨지 않음")
        return app
    }

    /// 다시 켜기: 강제 종료 후 같은 인자로 실행.
    func relaunch(_ app: XCUIApplication) {
        app.terminate()
        app.launch()
        XCTAssertTrue(startButton(app).waitForExistence(timeout: 15), "다시 켠 뒤 메인 화면이 뜨지 않음")
    }

    func startButton(_ app: XCUIApplication) -> XCUIElement {
        app.buttons.containing(.image, identifier: "play.fill").firstMatch
    }
    func stopButton(_ app: XCUIApplication) -> XCUIElement {
        app.buttons.containing(.image, identifier: "stop.fill").firstMatch
    }

    func shot(_ app: XCUIApplication, _ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    func dump(_ app: XCUIApplication, _ name: String) {
        print("QADUMP-BEGIN \(name)\n\(app.debugDescription)\nQADUMP-END \(name)")
    }

    /// 'Tempo' 버튼 값에서 BPM 숫자.
    func bpm(_ app: XCUIApplication) -> Int {
        let v = (app.sliders.firstMatch.value as? String) ?? ""
        return Int(v.components(separatedBy: CharacterSet.decimalDigits.inverted).first { !$0.isEmpty } ?? "") ?? -1
    }

    func scrollTo(_ app: XCUIApplication, _ el: XCUIElement, max: Int = 8) {
        for _ in 0..<max where !(el.exists && el.isHittable) { app.swipeUp() }
    }

    /// 영어 화면: 도움말 → 모든 명령 → 그 버튼.
    func openFromCommands(_ app: XCUIApplication, _ label: String) {
        app.buttons["Help"].tap()
        XCTAssertTrue(app.buttons["All commands"].waitForExistence(timeout: 5))
        app.buttons["All commands"].tap()
        XCTAssertTrue(app.navigationBars["Voice Commands"].waitForExistence(timeout: 5))
        let b = app.buttons[label]
        scrollTo(app, b)
        b.tap()
    }

    /// 음표 카드(1/4 · 1/8 사이 빈 곳)를 두 번 눌러 악센트 편집 열기 — 언어와 무관하게 자리로.
    func openAccentsByDoubleTap(_ app: XCUIApplication) {
        let quarter = app.buttons.matching(NSPredicate(format: "selected == true")).allElementsBoundByIndex
            .map(\.frame).filter { $0.height > 50 }.first ?? app.buttons["Quarter notes"].frame
        let eighthMinX = quarter.maxX + 12
        let p = CGVector(dx: ((quarter.maxX + eighthMinX) / 2) / app.frame.width,
                         dy: (quarter.minY + 4) / app.frame.height)
        app.coordinate(withNormalizedOffset: p).doubleTap()
    }

    func cell(_ app: XCUIApplication, beat: Int) -> XCUIElement {
        app.buttons["Beat \(beat), click 1"]
    }
}
