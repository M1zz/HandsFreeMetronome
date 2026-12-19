import SwiftUI
import TipKit
import os
import LeeoKit
import UserNotifications

@main
struct HandsFreeMetronomeApp: App {
    @Environment(\.scenePhase) private var scenePhase

    init() {
        // 정한 연습 시간 알림을 누르면 그 빠르기로 연다 (→ ComebackReminder.swift).
        UNUserNotificationCenter.current().delegate = ComebackReminderDelegate.shared
        // 백업 금고는 무엇보다 먼저 — 예약된 복원을 설정(UserDefaults) · TipKit 저장소가 열리기 전에 적용한다.
        // 아래 Telemetry.start() 의 bootstrap 이 다시 부르지만, 한 번만 켜진다.
        LeeoVault.start(HandsFreeMetronomeSpec.self)

        // Crash-loop guard first — two launches in a row that never reached the
        // first screen open this one in safe mode (→ Operations.swift).
        LaunchGuard.begin()
        if !LaunchGuard.isSafeMode {
            do {
                try Tips.configure([
                    .displayFrequency(.immediate),
                    .datastoreLocation(.applicationDefault)
                ])
            } catch {
                Log.app.error("TipKit configure failed: \(error.localizedDescription, privacy: .public)")
            }
        }
        // 실행 횟수 · 분석 싱크 · 크래시 진단 · 설치 스냅샷과 하루 한 번 app_open (→ Telemetry.swift).
        Telemetry.start()
    }

    var body: some Scene {
        WindowGroup {
            // The satisfaction prompt is asked right after practice (ContentView),
            // not on launch.
            ContentView()
                .environment(\.locale, .app)   // Arabic writes numbers 0-9 (Locale.app)
                // 개발자가 보낸 의견에 답장하면, 앱이 앞으로 올 때 답장을 시트로 보여 준다 (LeeoKit).
                .leeoFeedbackReplyNotice(HandsFreeMetronomeSpec.self)
                // 감사 · 축하, 그리고 두 번째 실행부터 Siri 에게 할 말을 한 번 알린다 (LeeoKit).
                .leeoCelebrations(appName: HandsFreeMetronomeSpec.displayName)
                // iPhone Duo: measures the fold and keeps sheets and alerts off it (LeeoKit Fold).
                .foldAware()
        }
        // 뒤로 갈 때 알림 본문을 오늘 기록으로 다시 쓴다.
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { ComebackReminder.refresh() }
        }
    }
}
