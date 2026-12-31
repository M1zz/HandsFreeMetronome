import SwiftUI
import UserNotifications

/// 정한 연습 시간에 다시 부르는 알림 — 기기 안에서만 예약한다(서버 없음). 무료 기능이라 요금제 게이트가 없다.
/// 본문은 예약할 때 저장한 연습 기록으로 만들고, 앱이 뒤로 갈 때 · 설정이 바뀔 때 다시 예약한다.
/// 누르면 `link` 를 앱 스킴으로 연다 → ContentView 의 onOpenURL 이 그 빠르기를 맞춘다.
enum ComebackReminder {
    static let onKey = "comeback.on"
    /// 자정부터 센 분.
    static let timeKey = "comeback.minutes"
    static let defaultMinutes = 19 * 60
    private static let id = "comeback.daily"

    /// 다음에 울릴 시각.
    static func nextFire(after now: Date, minutes: Int, calendar: Calendar = .current) -> Date? {
        calendar.nextDate(after: now, matching: DateComponents(hour: minutes / 60, minute: minutes % 60),
                          matchingPolicy: .nextTime)
    }

    /// 켜져 있으면 지금 기록으로 다시 예약하고, 꺼져 있으면 지운다.
    @MainActor static func refresh() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [id])
        let defaults = UserDefaults.standard
        guard defaults.bool(forKey: onKey) else { return }
        let minutes = defaults.object(forKey: timeKey) as? Int ?? defaultMinutes

        // 지난번 연습이 정해 준 시작 빠르기, 없으면 마지막으로 쓴 빠르기.
        let content = UNMutableNotificationContent()
        content.title = String(localized: "Time to practice")
        content.sound = .default
        var bpm = defaults.integer(forKey: "metronome.bpm")
        if let last = PracticeLog.shared.sessions.first {
            bpm = last.report.nextStart
            content.body = String(localized: "Start at \(bpm) BPM, where your last run said to pick up.")
        } else if bpm > 0 {
            content.body = String(localized: "Your click is waiting at \(bpm) BPM. Ten minutes is enough.")
        } else {
            content.body = String(localized: "Even ten minutes counts. Your click is ready.")
        }
        if bpm > 0 { content.userInfo = ["link": "com.leeo.handsfreemetronome://handoff/tempo?bpm=\(bpm)"] }

        let trigger = UNCalendarNotificationTrigger(
            dateMatching: DateComponents(hour: minutes / 60, minute: minutes % 60), repeats: true)
        center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }
}

/// 알림을 누르면 담아 둔 링크를 연다. 앱이 앞에 있어도 배너를 보인다.
final class ComebackReminderDelegate: NSObject, UNUserNotificationCenterDelegate, @unchecked Sendable {
    static let shared = ComebackReminderDelegate()

    /// `@MainActor` 가 없으면 끝났다는 답이 메인 밖에서 나가 UIKit 이 앱을 멈춘다(알림을 누르면 꺼짐).
    @MainActor
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        guard let link = response.notification.request.content.userInfo["link"] as? String,
              let url = URL(string: link) else { return }
        await MainActor.run { UIApplication.shared.open(url) }
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}

/// 설정의 스위치 하나 + 시각. 처음 켤 때 권한을 묻고, 막혀 있으면 설정 앱으로 가는 한 줄을 보인다.
struct ComebackReminderRows: View {
    let title: LocalizedStringKey
    @AppStorage(ComebackReminder.onKey) private var on = false
    @AppStorage(ComebackReminder.timeKey) private var minutes = ComebackReminder.defaultMinutes
    @State private var denied = false

    var body: some View {
        Toggle(title, isOn: $on)
            .onChange(of: on) { _, isOn in
                guard isOn else { return ComebackReminder.refresh() }
                Task {
                    let granted = (try? await UNUserNotificationCenter.current()
                        .requestAuthorization(options: [.alert, .sound])) ?? false
                    denied = !granted
                    if !granted { on = false }
                    ComebackReminder.refresh()
                }
            }
            .task {
                let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
                denied = on && status == .denied
            }
        if on {
            DatePicker("Time", selection: time, displayedComponents: .hourAndMinute)
        }
        if denied {
            Button("Notifications are off. Turn them on in Settings.") {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            }
            .font(.body)
        }
    }

    private var time: Binding<Date> {
        Binding {
            Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: .now) ?? .now
        } set: { date in
            let c = Calendar.current.dateComponents([.hour, .minute], from: date)
            minutes = (c.hour ?? 0) * 60 + (c.minute ?? 0)
            ComebackReminder.refresh()
        }
    }
}
