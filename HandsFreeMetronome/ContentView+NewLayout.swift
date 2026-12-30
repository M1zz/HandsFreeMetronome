import SwiftUI
import UIKit
import TipKit
import LeeoKit

/// 새 짜임 (설정 ▸ 앞으로 만들 기능 ▸ 새 디자인 미리 써 보기, `design.new`). 기본은 꺼짐.
///
/// 실물 메트로놈에서 가져왔다: 흔들리는 추, 눈금, 큰 숫자 하나. 악기를 든 채 멀리서 보는 화면이라
/// 지금 박과 BPM 숫자만 크게 두고, 카드는 없다. 박자 · 분할 · 악센트 · 타이머 · 연습 모드 · 튜너 ·
/// 박 보기 · 도움말 · 설정은 오른쪽 위 메뉴 하나로 옮겼다(기능은 그대로, `ContentView+Logic` 의 같은 함수를 부른다).
/// 지금 화면(`portraitLayout` · `landscapeLayout`)은 스위치를 끈 동안 그대로 쓰인다.
/// 모두에게 낼 때 그쪽을 지우고 로드맵 항목을 `.shipped` 로 옮긴다.
extension ContentView {
    /// 아이폰 크기 화면만. 보면대 위 iPad(`standLayout`)와 보조 접근(`assistiveAccessLayout`)은 지금 그대로다.
    var usesNewLayout: Bool { newDesign && !isStand && !assistiveAccess }

    var newLayout: some View {
        Group {
            if vSizeClass == .compact && !fold.isUnfolded {
                // 가로: 왼쪽에 박, 오른쪽에 숫자와 조작.
                HStack(spacing: 20) {
                    newBeat
                    VStack(spacing: 8) {
                        newTopBar
                        Spacer(minLength: 0)
                        newTempo
                        Spacer(minLength: 0)
                        newVoiceLine
                        newTransport
                    }
                    .frame(maxWidth: .infinity)
                }
            } else {
                VStack(spacing: 12) {
                    newTopBar
                    // 펼친 폴더블에서는 박이 접힌 선 건너편 칸에 선다.
                    if fold.isUnfolded { Spacer(minLength: 0) } else { newBeat }
                    newTempo
                    tipAsk
                    newVoiceLine
                    newTransport
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 12)
    }

    // MARK: 박 — 추

    /// 멈춰 있을 때도 같은 그림이 쉬고 있다: 마디의 박 수만큼, 첫 박은 빨강.
    var newBeat: some View {
        ZStack {
            switch vizMode {
            case .bounce: bounceViz.transition(.opacity)
            case .orbit:  orbitViz.transition(.opacity)
            case .sweep:  sweepViz.transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: vizModeRaw)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .coachAnchor("beat")
    }

    // MARK: 빠르기 — 큰 숫자 하나와 눈금

    var newTempo: some View {
        VStack(spacing: 2) {
            // 숫자를 박에 맞춰 두드리면 그 빠르기가 된다(탭 템포).
            Text("\(metronome.bpm)")
                .font(.system(size: vSizeClass == .compact ? min(bigBpmSize, 84) : bigBpmSize,
                              weight: .bold, design: .rounded))
                .leeoRolling(metronome.bpm)
                .lineLimit(1)
                .minimumScaleFactor(0.4)
                .foregroundStyle(beatScale > 1.0 ? cue : Color.primary)
                .scaleEffect(beatScale)
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
                .onTapGesture { tapTempo() }
                .accessibilityLabel("Tempo")
                .accessibilityValue("\(metronome.bpm) BPM, \(MetronomeEngine.tempoName(for: metronome.bpm))")
                .accessibilityAddTraits(.isButton)
                .accessibilityInputLabels(["Tempo", "Tap tempo"])
            Text(metronome.speedTrainerOn
                 ? tempoSubtitle
                 : "BPM · \(MetronomeEngine.tempoName(for: metronome.bpm))")
                .font(.headline)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
                .foregroundStyle(metronome.speedTrainerOn ? cue : Color(.label).opacity(0.7))
                .accessibilityHidden(!metronome.speedTrainerOn)   // 위 숫자가 이미 읽어 준다
            HStack(spacing: 16) {
                stepButton(systemName: "minus.circle.fill", delta: -1)
                Slider(value: bpmBinding, in: 30...260, step: 1)
                    .tint(cue)
                    .accessibilityLabel("Tempo")
                    .accessibilityValue("\(metronome.bpm) BPM")
                    .accessibilityInputLabels(["Tempo", "Tempo slider", "BPM"])
                stepButton(systemName: "plus.circle.fill", delta: 1)
            }
            .padding(.top, 10)
        }
        .coachAnchor("tempo")
    }

    // MARK: 위 — 남은 시간(타이머를 켰을 때만)과 도구 메뉴

    var newTopBar: some View {
        HStack(spacing: 12) {
            if metronome.practiceTimerOn {
                Button { openTimer() } label: {
                    Label(timerText(metronome.practiceTimerRemaining), systemImage: "timer")
                        .font(.system(.title2, design: .rounded).weight(.semibold))
                        .monospacedDigit()
                        .contentTransition(.numericText(countsDown: true))
                        .animation(.default, value: metronome.practiceTimerRemaining)
                }
                .tint(cue)
                .accessibilityLabel("Practice timer")
                .accessibilityValue(timerSpokenValue)
                .accessibilityInputLabels(["Timer", "Practice timer"])
            }
            Spacer(minLength: 0)
            newToolsMenu
        }
        .frame(minHeight: 44)
    }

    /// 한 단계 뒤로 옮긴 것들. 고르는 것은 그 자리에서 고르고, 화면이 필요한 것은 그 화면을 연다.
    var newToolsMenu: some View {
        Menu {
            Section {
                Picker(selection: Binding(get: { metronome.beatsPerMeasure },
                                          set: { metronome.setBeatsPerMeasure($0) })) {
                    ForEach(1...maxBeats, id: \.self) { n in
                        Text("\(n) beats").tag(n)
                    }
                } label: {
                    Label("Beats", systemImage: "circle.grid.3x3")
                }
                .pickerStyle(.menu)
                Picker(selection: Binding(get: { metronome.subdivision },
                                          set: { metronome.setSubdivision($0) })) {
                    Text("Quarter notes").tag(1)
                    Text("Eighth notes").tag(2)
                    Text("Triplets").tag(3)
                    Text("Sixteenth notes").tag(4)
                } label: {
                    Label("Subdivision", systemImage: "music.note")
                }
                .pickerStyle(.menu)
                Button { openAccents() } label: { Label("Accents", systemImage: "waveform.path") }
            }
            Section {
                Button { openTimer() } label: { Label("Practice timer", systemImage: "timer") }
                Button { openPractice() } label: {
                    Label("Practice mode", systemImage: "chart.line.uptrend.xyaxis")
                }
                Button { openTuner() } label: { Label("Tuner", systemImage: "tuningfork") }
            }
            Section {
                Picker(selection: $vizModeRaw) {
                    Text("Bounce view").tag(BeatVizMode.bounce.rawValue)
                    Text("Orbit view").tag(BeatVizMode.orbit.rawValue)
                    Text("Ring sweep view").tag(BeatVizMode.sweep.rawValue)
                } label: {
                    Label("Beat view", systemImage: "circle.circle")
                }
                .pickerStyle(.menu)
                Button { showHelp() } label: { Label("Help", systemImage: "questionmark.circle") }
                Button { present(.settings) } label: { Label("Settings", systemImage: "gearshape") }
            }
        } label: {
            Image(systemName: "ellipsis.circle")
                .font(.title2)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .tint(cue)
        .accessibilityLabel("Tools")
        .accessibilityInputLabels(["Tools", "Settings", "Help"])
        .popoverTip(HelpVoiceTip())
    }

    // MARK: 음성 — 한 줄

    /// 듣는 중이면 파형과 방금 알아들은 명령. 꺼 두었으면 비어 있다(마이크 단추가 상태를 말한다).
    /// 권한이 막혔을 때만 이유를 적는다.
    var newVoiceLine: some View {
        let blocked = voice.status == .denied || voice.status == .unavailable
        return HStack(spacing: 10) {
            if voice.isListening {
                VoiceWaveform(level: voice.level, color: cue).frame(width: 40, height: 16)
                Text(lastCommandText.isEmpty ? String(localized: "Listening…") : lastCommandText)
                    .font(.subheadline.weight(lastCommandText.isEmpty ? .regular : .semibold))
                    .foregroundStyle(lastCommandText.isEmpty ? Color(.label).opacity(0.7) : cue)
            } else if blocked {
                Image(systemName: "mic.slash.fill")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                Text(micMessage)
                    .font(.subheadline)
                    .foregroundStyle(.primary)
            }
            Spacer(minLength: 0)
        }
        .lineLimit(2)
        .frame(minHeight: 22)
        .coachAnchor("voice")
    }

    // MARK: 아래 — 마이크, 시작

    var newTransport: some View {
        HStack(spacing: 12) {
            Button { voice.toggle() } label: {
                Image(systemName: voice.isListening ? "mic.fill" : "mic.slash")
                    .font(.title2)
                    .foregroundStyle(voice.isListening ? cue : Color(.label).opacity(0.7))
                    .frame(width: 56, height: 56)
                    .background(Circle().fill(Color(.secondarySystemFill)))
                    .overlay {
                        // 테두리가 줄어드는 만큼 저절로 꺼질 때가 가깝다.
                        if voice.isListening {
                            Circle()
                                .trim(from: 0, to: muteProgress)
                                .stroke(cue, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                                .allowsHitTesting(false)
                        }
                    }
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(voice.isListening ? "Mute voice control" : "Listen for voice")
            .accessibilityInputLabels(voice.isListening
                ? ["Mute", "Stop listening"]
                : ["Listen", "Start listening"])
            .popoverTip(MicListeningTip())

            Button { metronome.toggle() } label: {
                Label(metronome.isPlaying ? "Stop" : "Start",
                      systemImage: metronome.isPlaying ? "stop.fill" : "play.fill")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(ink(on: metronome.isPlaying ? beatRed : cue))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.roundedRectangle(radius: 14))
            .controlSize(.large)
            .tint(metronome.isPlaying ? beatRed : cue)
            .accessibilityLabel(metronome.isPlaying ? "Stop metronome" : "Start metronome")
            .accessibilityInputLabels(metronome.isPlaying
                ? ["Stop", "Stop metronome", "Pause"]
                : ["Start", "Start metronome", "Play"])
            .popoverTip(VoiceControlTip())
            .coachAnchor("start")
        }
    }
}
