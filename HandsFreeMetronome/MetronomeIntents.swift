//
//  MetronomeIntents.swift
//  HandsFreeMetronome
//
//  손을 쓰지 않는 메트로놈이라 Siri 가 가장 잘 맞는 입구다. 모두 앱을 앞으로 띄우지 않고 뒤에서 돈다
//  (AudioPlaybackIntent — 화면과 같은 MetronomeEngine.shared, 같은 오디오 세션).
//   - "Start Not My Tempo": 마지막 박자로 바로 시작한다.
//   - "Set the tempo in Not My Tempo": 몇 BPM 인지 묻고 그 박자로 시작한다.
//   - "Not My Tempo faster": 5 빠르게 · 5 느리게 · 두 배 · 절반 — 음성 명령 faster / slower / double / half 와 같다.
//   - "What's the tempo in Not My Tempo": 지금 템포를 말해 준다.
//   - "Stop Not My Tempo": 멈춘다.
//

import AppIntents
import Foundation

struct StartMetronomeIntent: AudioPlaybackIntent {
    static let title = LocalizedStringResource("Start Metronome", comment: "Siri: start the metronome")
    static let description = IntentDescription(
        LocalizedStringResource("Starts the metronome at your last tempo.", comment: "Siri: start metronome description")
    )

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Int> & ProvidesDialog {
        let engine = MetronomeEngine.shared
        if !engine.isPlaying { engine.start() }
        return .result(value: engine.bpm, dialog: IntentDialog(
            LocalizedStringResource("Playing at \(engine.bpm) BPM.", comment: "Siri: metronome started. Argument is the BPM")))
    }
}

struct SetTempoIntent: AudioPlaybackIntent {
    static let title = LocalizedStringResource("Set Tempo", comment: "Siri: set the metronome tempo")
    static let description = IntentDescription(
        LocalizedStringResource("Sets the tempo and starts the metronome.", comment: "Siri: set tempo description")
    )

    @Parameter(title: LocalizedStringResource("BPM", comment: "Siri: beats per minute parameter"),
               description: LocalizedStringResource("The tempo in beats per minute, from 30 to 260.", comment: "Siri: BPM parameter description"),
               inclusiveRange: (30, 260),
               requestValueDialog: IntentDialog(LocalizedStringResource("What tempo?", comment: "Siri: ask for the BPM")))
    var bpm: Int

    static var parameterSummary: some ParameterSummary {
        Summary("Set the tempo to \(\.$bpm) BPM")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Int> & ProvidesDialog {
        let engine = MetronomeEngine.shared
        engine.setTempo(bpm)   // clamps to 30…260 like every other way in
        if !engine.isPlaying { engine.start() }
        return .result(value: engine.bpm, dialog: IntentDialog(
            LocalizedStringResource("Playing at \(engine.bpm) BPM.", comment: "Siri: metronome started. Argument is the BPM")))
    }
}

/// 음성 명령 faster · slower · double · half 와 같은 걸음
enum TempoStepAppEnum: String, AppEnum {
    case faster, slower, double, half

    static let typeDisplayRepresentation = TypeDisplayRepresentation(
        name: LocalizedStringResource("Tempo Change", comment: "Siri: kind of tempo change"))
    static let caseDisplayRepresentations: [TempoStepAppEnum: DisplayRepresentation] = [
        .faster: DisplayRepresentation(title: LocalizedStringResource("Faster", comment: "Siri: tempo +5"),
                                       synonyms: [LocalizedStringResource("Speed Up", comment: "Siri: synonym for faster")]),
        .slower: DisplayRepresentation(title: LocalizedStringResource("Slower", comment: "Siri: tempo -5"),
                                       synonyms: [LocalizedStringResource("Slow Down", comment: "Siri: synonym for slower")]),
        .double: DisplayRepresentation(title: LocalizedStringResource("Double Time", comment: "Siri: tempo ×2")),
        .half: DisplayRepresentation(title: LocalizedStringResource("Half Time", comment: "Siri: tempo ÷2")),
    ]

    /// 이 걸음 뒤의 BPM (범위는 엔진이 30…260 으로 자른다)
    func apply(to bpm: Int) -> Int {
        switch self {
        case .faster: return bpm + 5
        case .slower: return bpm - 5
        case .double: return bpm * 2
        case .half:   return bpm / 2
        }
    }
}

struct AdjustTempoIntent: AudioPlaybackIntent {
    static let title = LocalizedStringResource("Change Tempo", comment: "Siri: nudge the tempo")
    static let description = IntentDescription(
        LocalizedStringResource("Makes the tempo 5 BPM faster or slower, or doubles or halves it.", comment: "Siri: change tempo description")
    )

    @Parameter(title: LocalizedStringResource("Change", comment: "Siri: tempo change parameter"), default: .faster)
    var step: TempoStepAppEnum

    static var parameterSummary: some ParameterSummary {
        Summary("Make the tempo \(\.$step)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Int> & ProvidesDialog {
        let engine = MetronomeEngine.shared
        engine.setTempo(step.apply(to: engine.bpm))
        return .result(value: engine.bpm, dialog: IntentDialog(
            LocalizedStringResource("Tempo is now \(engine.bpm) BPM.", comment: "Siri: tempo changed. Argument is the BPM")))
    }
}

/// "지금 템포 몇이야?" — 앱을 열지 않고 BPM 을 말해 준다.
struct CurrentTempoIntent: AppIntent {
    static let title = LocalizedStringResource("Current Tempo", comment: "Siri: read the current tempo")
    static let description = IntentDescription(
        LocalizedStringResource("Tells you the current tempo in BPM.", comment: "Siri: current tempo description")
    )

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Int> & ProvidesDialog {
        let engine = MetronomeEngine.shared
        let name = MetronomeEngine.tempoName(for: engine.bpm)
        let dialog = engine.isPlaying
            ? LocalizedStringResource("Playing at \(engine.bpm) BPM (\(name)).", comment: "Siri: current tempo while playing. Arguments: BPM, Italian tempo marking")
            : LocalizedStringResource("Set to \(engine.bpm) BPM (\(name)), stopped.", comment: "Siri: current tempo while stopped. Arguments: BPM, Italian tempo marking")
        return .result(value: engine.bpm, dialog: IntentDialog(dialog))
    }
}

struct StopMetronomeIntent: AudioPlaybackIntent {
    static let title = LocalizedStringResource("Stop Metronome", comment: "Siri: stop the metronome")
    static let description = IntentDescription(
        LocalizedStringResource("Stops the metronome.", comment: "Siri: stop metronome description")
    )

    @MainActor
    func perform() async throws -> some IntentResult {
        MetronomeEngine.shared.stop()
        return .result()
    }
}

struct MetronomeShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: StartMetronomeIntent(),
            phrases: ["Turn on the metronome in \(.applicationName)", "Start \(.applicationName)", "Start the metronome in \(.applicationName)"],
            shortTitle: "Start Metronome",
            systemImageName: "metronome"
        )
        AppShortcut(
            intent: SetTempoIntent(),
            phrases: ["Set a new tempo in \(.applicationName)", "Set the tempo in \(.applicationName)", "Change tempo in \(.applicationName)"],
            shortTitle: "Set Tempo",
            systemImageName: "dial.medium"
        )
        AppShortcut(
            intent: AdjustTempoIntent(),
            phrases: ["Go \(\.$step) in \(.applicationName)", "\(\.$step) in \(.applicationName)", "Make \(.applicationName) \(\.$step)"],
            shortTitle: "Change Tempo",
            systemImageName: "plusminus"
        )
        AppShortcut(
            intent: CurrentTempoIntent(),
            phrases: ["What tempo is \(.applicationName) at", "What's the tempo in \(.applicationName)", "Current tempo in \(.applicationName)"],
            shortTitle: "Current Tempo",
            systemImageName: "speaker.wave.2"
        )
        AppShortcut(
            intent: StopMetronomeIntent(),
            phrases: ["Turn off the metronome in \(.applicationName)", "Stop \(.applicationName)", "Stop the metronome in \(.applicationName)"],
            shortTitle: "Stop Metronome",
            systemImageName: "stop.fill"
        )
    }
}
