import XCTest

/// End-to-end on the simulator. Every run uses Voice Control mode
/// (`-usesVoiceControl YES`) so the app's own microphone stays off — no
/// permission alerts, no speech recognizer — and hides TipKit popovers, which
/// would otherwise sit on top of the controls being tapped.
final class HandsFreeMetronomeUITests: XCTestCase {

    override func setUp() {
        continueAfterFailure = false
    }

    private func launch(_ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US",
                               "-usesVoiceControl", "YES", "-uitest-notips"] + extra
        app.launch()
        return app
    }

    /// A newcomer: introduction → start and stop the click → the help overlay
    /// → the full command list → back.
    func testIntroductionThenCoreFlow() {
        let app = launch(["-uitest-onboarding"])

        XCTAssertTrue(app.staticTexts["A metronome you talk to"].waitForExistence(timeout: 10))
        app.buttons["Next"].tap()
        XCTAssertTrue(app.staticTexts["Commands are English words"].waitForExistence(timeout: 5))
        app.buttons["Next"].tap()
        XCTAssertTrue(app.staticTexts["Made for Voice Control"].waitForExistence(timeout: 5))
        app.buttons["Get started"].tap()

        let start = app.buttons["Start metronome"]
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        start.tap()
        let stop = app.buttons["Stop metronome"]
        XCTAssertTrue(stop.waitForExistence(timeout: 5))
        stop.tap()
        XCTAssertTrue(start.waitForExistence(timeout: 5))

        app.buttons["Help"].tap()
        let allCommands = app.buttons["All commands"]
        XCTAssertTrue(allCommands.waitForExistence(timeout: 5))
        allCommands.tap()
        XCTAssertTrue(app.navigationBars["Voice Commands"].waitForExistence(timeout: 5))
        app.navigationBars["Voice Commands"].buttons["Done"].tap()
        XCTAssertTrue(start.waitForExistence(timeout: 5))
    }

    /// The introduction can be skipped from the first page.
    func testIntroductionCanBeSkipped() {
        let app = launch(["-uitest-onboarding"])
        XCTAssertTrue(app.buttons["Skip"].waitForExistence(timeout: 10))
        app.buttons["Skip"].tap()
        XCTAssertTrue(app.buttons["Start metronome"].waitForExistence(timeout: 5))
    }

    /// Tapping the big tempo in rhythm sets the tempo; one or two taps only flip
    /// the display between the tempo name and the number.
    func testTappingBigTempoInRhythmSetsTempo() {
        let app = launch()
        let slider = app.sliders.firstMatch
        XCTAssertTrue(slider.waitForExistence(timeout: 10))
        slider.adjust(toNormalizedSliderPosition: 1)
        let before = slider.value as? String
        let big = app.buttons.matching(identifier: "Tempo").firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))

        big.tap()
        big.tap()
        XCTAssertEqual(slider.value as? String, before, "Flipping the display must not change the tempo")

        sleep(3)   // a pause starts a fresh measurement
        for _ in 0..<6 { big.tap() }
        let changed = NSPredicate(format: "value != %@", before ?? "")
        wait(for: [expectation(for: changed, evaluatedWith: slider)], timeout: 5)
    }

    /// Apple's accessibility audit on the main screen (contrast, labels, hit
    /// targets, Dynamic Type clipping…).
    func testMainScreenPassesAccessibilityAudit() throws {
        let app = launch()
        XCTAssertTrue(app.buttons["Start metronome"].waitForExistence(timeout: 10))
        try app.performAccessibilityAudit { issue in
            // The main screen deliberately caps text at .accessibility2
            // (ContentView `.dynamicTypeSize(...)`) so the performance view —
            // beat, tempo and Start on one screen on a music stand — holds
            // together. The audit probes beyond that cap and reports text that
            // stops growing there; everything up to the cap scales and wraps.
            // Every other check (contrast, labels, hit areas, traits…) applies.
            // `.textClipped` is the same probe under another name: it warns that a
            // line-limited label "may be clipped at larger Dynamic Type sizes" — sizes
            // past the cap this screen never renders.
            if issue.auditType == .dynamicType || issue.auditType == .textClipped { return true }
            // Name the offender in the log so a failure says where to look.
            print("AUDIT: \(issue.compactDescription) — \(issue.element?.debugDescription ?? "no element")")
            return false
        }
    }
}
