import SwiftUI
import Charts
import LeeoKit

/// How a timed run went: the tempo over time, the top speed, where the climb got
/// stuck, and where to start next time — with Save, for the runs worth keeping.
/// Used as the sheet when the timer ends and as a saved run in `PracticeLogView`.
struct PracticeReportView: View {
    let session: PracticeSession
    @ObservedObject var log: PracticeLog = .shared
    /// "Set this tempo" — the owner applies it.
    let onUseTempo: (Int) -> Void
    /// Set only for someone without Pro, on the report of a run that just ended:
    /// one row that says what Practice mode would do next time, and opens the paywall.
    var onPracticeMode: (() -> Void)? = nil

    private let cue = Color.cue
    /// Chart value names — read by VoiceOver's audio graph, the same in every language.
    private enum Axis { static let time = "min", bpm = "BPM" }
    private var report: PracticeReport { session.report }

    var body: some View {
        List {
            Section {
                chart
                    // Low enough that the first screen ends on a whole card, not a row cut by Save.
                    .frame(height: 180)
                    .padding(.vertical, 8)
                    .leeoStagger(0)   // 컷의 호흡: 그래프 → 핵심 숫자 → 다음 연습.
            } header: {
                Text(session.date.formatted(date: .abbreviated, time: .shortened)
                     + " · " + duration(session.seconds))
            }
            // Right under the chart, so it shows without scrolling when the report opens.
            if let onPracticeMode {
                Section {
                    Button(action: onPracticeMode) {
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: ProFeature.practice.icon)
                                .font(.title3)
                                .foregroundStyle(cue)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(ProFeature.practice.title)
                                    .font(.body.weight(.semibold))
                                    .foregroundStyle(Color.primary)
                                Text(ProFeature.practice.detail)
                                    .font(.body)
                                    .foregroundStyle(Color.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 8)
                            Text(verbatim: "Pro")
                                .font(.body.weight(.semibold))
                                .foregroundStyle(cue)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .leeoStagger(2)
                }
            }
            Section {
                row("Tempo", value: "\(report.startBPM) → \(report.endBPM) BPM").leeoStagger(1)
                row("Top speed", value: "\(report.peakBPM) BPM",
                    detail: String(localized: "Held for \(duration(report.peakSeconds))", locale: .app)).leeoStagger(1)
                flow.leeoStagger(1)
            }
            Section {
                row("Next time", value: String(localized: "Start at \(report.nextStart) BPM", locale: .app),
                    detail: adviceText).leeoStagger(2)
                Button {
                    onUseTempo(report.nextStart)
                } label: {
                    Label("Set this tempo", systemImage: "metronome")
                }
                .tint(cue)
                .leeoStagger(2)
            }
        }
        // Save stays in reach at the bottom, however long the report runs.
        .safeAreaInset(edge: .bottom) { saveButton }
    }

    private var saveButton: some View {
        let saved = log.isSaved(session)
        return Button {
            log.save(session)
        } label: {
            Label {
                saved ? Text("Saved") : Text("Save")
            } icon: {
                LeeoPhaseIcon(saved ? .done : .idle, idle: "square.and.arrow.down")
            }
                .font(.headline)
                .foregroundStyle(saved ? Color.secondary : Color.onCue)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(saved ? Color(.tertiarySystemFill) : cue))
        }
        .buttonStyle(.plain)
        .disabled(saved)
        .accessibilityInputLabels(["Save"])
        .padding(.horizontal, 20)
        // Room above too, so a row scrolling past doesn't sit half under the button.
        .padding(.vertical, 8)
        .background(Color(.systemGroupedBackground))
    }

    // MARK: Chart

    private var chart: some View {
        let lowest = report.holds.map(\.bpm).min() ?? report.startBPM
        return Chart {
            // Where the climb got stuck: a soft band behind the line.
            ForEach(report.walls) { wall in
                RectangleMark(xStart: .value(Axis.time, wall.hold.start / 60),
                              xEnd: .value(Axis.time, (wall.hold.start + wall.hold.seconds) / 60))
                    .foregroundStyle(Color.orange.opacity(0.18))
            }
            ForEach(Array(session.points.enumerated()), id: \.offset) { _, p in
                LineMark(x: .value(Axis.time, p.second / 60), y: .value(Axis.bpm, p.bpm))
                    .interpolationMethod(.stepEnd)
                    .foregroundStyle(cue)
                    .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
            }
            RuleMark(y: .value(Axis.bpm, report.peakBPM))
                .foregroundStyle(cue.opacity(0.4))
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
        }
        .chartXScale(domain: 0...max(session.seconds / 60, 1))
        .chartYScale(domain: max(0, lowest - 10)...(report.peakBPM + 10))
        .chartXAxis {
            AxisMarks { value in
                AxisGridLine()
                AxisValueLabel {
                    if let minutes = value.as(Double.self) { Text(verbatim: "\(Int(minutes))′") }
                }
            }
        }
        // Time runs left to right in every language; mirrored, the labels and the line misalign.
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityLabel(Text(verbatim: bpmRange(report.startBPM, report.endBPM)))
    }

    // MARK: Rows

    @ViewBuilder
    private var flow: some View {
        if report.walls.isEmpty {
            row("Flow", value: report.peakBPM > report.startBPM
                ? String(localized: "Rose evenly") : String(localized: "Stayed at one tempo"))
        } else {
            row("Flow", value: report.walls.prefix(3).map(wallText).joined(separator: "\n"))
        }
    }

    private func wallText(_ wall: PracticeReport.Wall) -> String {
        switch wall.kind {
        case .stuck: return String(localized: "Stuck at \(wall.hold.bpm) BPM for \(duration(wall.hold.seconds))", locale: .app)
        case .backedOff: return String(localized: "Backed off from \(wall.hold.bpm) BPM", locale: .app)
        }
    }

    private var adviceText: String {
        switch report.advice {
        case .warmUpToWall: return String(localized: "A little below where it got hard, so you reach it warmed up.")
        case .halfway: return String(localized: "Halfway up today’s climb: start warm, finish faster.")
        case .stepUp: return String(localized: "One step faster than today.")
        }
    }

    private func row(_ title: LocalizedStringKey, value: String, detail: String? = nil) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).foregroundStyle(.secondary)
            Spacer(minLength: 12)
            VStack(alignment: .trailing, spacing: 2) {
                Text(value).font(.body.weight(.semibold)).monospacedDigit()
                if let detail {
                    Text(detail).font(.body).foregroundStyle(.secondary)
                }
            }
            .multilineTextAlignment(.trailing)
        }
        .accessibilityElement(children: .combine)
    }

    private func duration(_ seconds: Double) -> String {
        Duration.seconds(seconds.rounded())
            .formatted(.units(allowed: [.minutes, .seconds], width: .abbreviated).locale(.app))
    }
}

/// The runs the player saved, newest first; swipe to delete.
struct PracticeLogView: View {
    @ObservedObject var log: PracticeLog = .shared
    let onUseTempo: (Int) -> Void

    var body: some View {
        List {
            if log.sessions.isEmpty {
                Text("No saved practice yet. When the timer ends, tap Save.")
                    .foregroundStyle(.secondary)
            }
            ForEach(log.sessions) { session in
                NavigationLink {
                    PracticeReportView(session: session, onUseTempo: onUseTempo)
                        .navigationTitle(session.date.formatted(date: .abbreviated, time: .omitted))
                } label: {
                    let r = session.report
                    VStack(alignment: .leading, spacing: 2) {
                        Text(session.date.formatted(date: .abbreviated, time: .shortened))
                        Text(verbatim: bpmRange(r.startBPM, r.peakBPM))
                            .font(.body).foregroundStyle(.secondary).monospacedDigit()
                    }
                }
            }
            .onDelete { log.delete(at: $0) }
        }
        .navigationTitle("Saved practice")
    }
}

/// "80 → 120 BPM" kept as one left-to-right run (isolated), so the arrow still points from
/// the start to the peak inside right-to-left (Arabic) text.
func bpmRange(_ from: Int, _ to: Int) -> String {
    "\u{2066}\(from) → \(to) BPM\u{2069}"
}
