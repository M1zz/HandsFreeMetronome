import XCTest

/// 3. 다국어 — 언어마다 주요 화면을 돌며 번역 구멍 · 키 노출 · 화면이 안 뜨는 것을 잡는다.
/// 문구가 아니라 아이콘 식별자 · 자리 · 종류로 찾는다.
final class QALocalizationTests: QABase {

    private var issues: [String] = []
    private var lang = ""

    func testKorean() { tour(lang: "ko", locale: "ko_KR") }
    func testEnglishUS() { tour(lang: "en-US", locale: "en_US") }

    // MARK: 순회

    private func tour(lang: String, locale: String) {
        self.lang = lang
        issues = []

        // 소개 화면 3쪽
        var app = launchOnboarding(lang: lang, locale: locale)
        for page in 1...3 {
            check(app, "onboarding-\(page)")
            let next = bottomMostButton(app)
            XCTAssertNotNil(next, "\(lang) 소개 \(page)쪽에 다음 버튼이 없다")
            next?.tap(); sleep(1)
        }
        XCTAssertTrue(startButton(app).waitForExistence(timeout: 5), "\(lang) 소개를 마쳤는데 메인이 안 뜸")
        app.terminate()

        // 메인 · orbit · ring
        app = launch(lang: lang, locale: locale)
        for _ in 0..<3 where !app.buttons["circle.circle"].exists {
            viewSwitch(app)?.tap(); sleep(1)
        }
        check(app, "main")
        app.buttons["circle.circle"].tap(); sleep(1); check(app, "orbit")
        viewSwitch(app)?.tap(); sleep(1); check(app, "ring")
        viewSwitch(app)?.tap()

        // 도움말 겹화면 → 모든 명령
        app.buttons["questionmark.circle.fill"].tap(); sleep(1)
        check(app, "help")
        let all = allCommandsButton(app)
        XCTAssertNotNil(all, "\(lang) 도움말에서 '모든 명령' 버튼을 못 찾음")
        all?.tap(); sleep(2)
        XCTAssertTrue(app.navigationBars.firstMatch.waitForExistence(timeout: 5), "\(lang) 명령 목록이 안 뜸")
        check(app, "commands-1")
        app.swipeUp(); app.swipeUp(); sleep(1); check(app, "commands-2")
        app.swipeUp(); app.swipeUp(); sleep(1); check(app, "commands-3")
        app.swipeDown(); app.swipeDown(); app.swipeDown(); app.swipeDown()
        let opens = openLabelsInCommands(app)
        print("QA-OPENS \(lang): \(opens)")
        XCTAssertEqual(opens.count, 3, "\(lang) 명령 목록의 '열기' 버튼이 3개가 아님: \(opens)")
        app.terminate()

        // 연습 모드 · 악센트 · 튜너 — 명령 목록의 열기 버튼 순서대로
        for (i, name) in ["practice-mode", "accents", "tuner"].enumerated() {
            app = launch(lang: lang, locale: locale)
            goToCommands(app)
            let bs = openLabelsInCommands(app)
            guard bs.count > i else { issues.append("\(name): 열기 버튼 없음"); app.terminate(); continue }
            tapInList(app, bs[i]); sleep(2)
            check(app, name)
            app.terminate()
        }

        // 설정 — 끝까지
        app = launch(lang: lang, locale: locale)
        app.buttons["gearshape.fill"].tap(); sleep(2)
        check(app, "settings-1")
        app.swipeUp(); sleep(1); check(app, "settings-2")
        app.swipeUp(); sleep(1); check(app, "settings-3")
        app.swipeUp(); sleep(1); check(app, "settings-4")
        app.terminate()

        // 연습 타이머 시트
        app = launch(lang: lang, locale: locale)
        app.buttons.containing(.image, identifier: "timer").firstMatch.tap(); sleep(2)
        check(app, "practice-timer")
        app.terminate()

        print("QA-L10N-ISSUES \(lang) (\(issues.count))\n" + issues.joined(separator: "\n"))
        XCTAssertTrue(issues.isEmpty, "\(lang) 번역 문제 \(issues.count)건:\n" + issues.joined(separator: "\n"))
    }

    // MARK: 검사

    private func check(_ app: XCUIApplication, _ screen: String) {
        shot(app, "\(lang)-\(screen)")
        let labels = Set(app.descendants(matching: .any).allElementsBoundByIndex.compactMap { e -> String? in
            guard e.exists else { return nil }
            let l = e.label.trimmingCharacters(in: .whitespacesAndNewlines)
            return l.isEmpty ? nil : l
        })
        print("QA-LABELS \(lang) \(screen): " + labels.sorted().joined(separator: " | "))
        let keyLike = try! NSRegularExpression(pattern: "^[a-z][a-zA-Z0-9]*([._][a-zA-Z0-9]+){1,}$")
        for l in labels {
            let r = NSRange(l.startIndex..., in: l)
            if keyLike.firstMatch(in: l, range: r) != nil {
                issues.append("[\(screen)] 키가 그대로 보임: \(l)")
            }
            if !lang.hasPrefix("ko"), l.range(of: "[\\u3131-\\u318E\\uAC00-\\uD7A3]", options: .regularExpression) != nil {
                issues.append("[\(screen)] 한글이 보임: \(l)")
            }
            if lang.hasPrefix("ko"), l.range(of: "[\\u3040-\\u30FF]", options: .regularExpression) != nil {
                issues.append("[\(screen)] 일본어 글자가 보임: \(l)")
            }
        }
    }

    // MARK: 자리로 찾기

    private func launchOnboarding(lang: String, locale: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(\(lang))", "-AppleLocale", locale,
                               "-usesVoiceControl", "YES", "-uitest-notips", "-uitest-onboarding"]
        app.launch()
        sleep(3)
        return app
    }

    private func bottomMostButton(_ app: XCUIApplication) -> XCUIElement? {
        app.buttons.allElementsBoundByIndex.filter { $0.exists && $0.isHittable && $0.frame.width > 80 }
            .max { $0.frame.maxY < $1.frame.maxY }
    }

    private func viewSwitch(_ app: XCUIApplication) -> XCUIElement? {
        for id in ["circle.circle", "clock"] where app.buttons[id].exists { return app.buttons[id] }
        // bounce 아이콘(나머지 하나): 박 카드 오른쪽 위 작은 버튼
        return app.buttons.allElementsBoundByIndex.first {
            $0.frame.width < 40 && $0.frame.minY < 120 && $0.frame.minX > app.frame.width * 0.8
        }
    }

    /// 도움말 겹화면의 '모든 명령': 화면 위쪽, 아이콘 식별자 없는 가로로 긴 작은 버튼.
    private func allCommandsButton(_ app: XCUIApplication) -> XCUIElement? {
        app.buttons.allElementsBoundByIndex.first {
            $0.exists && $0.identifier.isEmpty && $0.frame.minY < 130 && $0.frame.minY > 40
                && $0.frame.width > 80 && $0.frame.height < 60
        }
    }

    private func goToCommands(_ app: XCUIApplication) {
        app.buttons["questionmark.circle.fill"].tap(); sleep(1)
        allCommandsButton(app)?.tap(); sleep(2)
    }

    /// 명령 목록 안의 버튼(내비게이션 막대 밖)을 위에서부터 내리며 모은다 — 연습 모드 · 악센트 · 튜너 순.
    private func openLabelsInCommands(_ app: XCUIApplication) -> [String] {
        var seen: [String] = []
        let list = app.collectionViews.firstMatch.exists ? app.collectionViews.firstMatch : app.tables.firstMatch
        for _ in 0..<8 {
            for b in list.buttons.allElementsBoundByIndex where b.exists && b.isHittable && !seen.contains(b.label) {
                seen.append(b.label)
            }
            app.swipeUp()
        }
        return Array(seen.suffix(3))  // 위쪽에 언어 고르기 버튼이 있다 — 맨 아래 셋이 열기 버튼
    }

    private func tapInList(_ app: XCUIApplication, _ label: String) {
        let b = app.buttons[label]
        for _ in 0..<6 where !(b.exists && b.isHittable) { app.swipeDown() }
        b.tap()
    }
}
