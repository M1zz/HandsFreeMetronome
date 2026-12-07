import SwiftUI
import UIKit

/// The app's colours, and why.
///
/// Not My Tempo is read out of the corner of your eye: the phone sits on a stand
/// while your eyes stay on the music and your hands on the instrument, often in a
/// dim practice room. So the key colour is chosen for peripheral vision in low
/// light, not for decoration.
///
/// • `cue` (cyan) — every beat, and everything you can act on. Peripheral and
///   low-light vision is carried by the rods, which peak around 500 nm — this
///   blue-green — so a beat in cue colour is the one you catch without looking.
///   It is also the colour of the blue "cue lights" backstage that signal a
///   performer to go while keeping eyes adjusted to the dark.
/// • `beatRed` — the downbeat. Red sits opposite cyan on the colour wheel, so
///   beat 1 is the loudest thing on screen, and the pair stays apart for
///   red-green colour blindness (cyan reads blue, red reads brown) — the old
///   gold-vs-red pair collapsed into one yellow-brown there.
/// • Green stays reserved for "on the mark": in tune, perfect tap.
///
/// Every role is an asset colorset with four looks (light, light high contrast,
/// dark, dark high contrast): text stays ≥4.5:1 on its background, ≥7:1 in high contrast.
/// Solid fills of any role carry `onCue` ink — white in light, near-black in dark.
extension Color {
    static let cue = Color("AccentColor")
    /// Text and icons drawn on a solid `cue`, `beatRed` or `onMark` fill.
    static let onCue = Color("OnCue")
    /// The downbeat, Stop, and "bad" timing.
    static let beatRed = Color("Downbeat")
    /// On the mark: in tune, perfect tap.
    static let onMark = Color("OnMark")
}
