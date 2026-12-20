import CoreSpotlight
import Foundation

/// 이름 붙여 둔 곡별 박 패턴을 아이폰 검색(Spotlight)에 싣는다. 누르면 그 박자 · 쪼갬 · 강세로 맞춘다 (→ ContentView). 무료.
enum PresetSpotlight {
    private static let domain = "accent-presets"

    /// 실려 있던 것을 지우고 지금 목록으로 바꾼다.
    static func index(_ presets: [AccentPreset]) async {
        let index = CSSearchableIndex.default()
        try? await index.deleteSearchableItems(withDomainIdentifiers: [domain])
        try? await index.indexSearchableItems(presets.map(item))
    }

    static func item(for preset: AccentPreset) -> CSSearchableItem {
        let attributes = CSSearchableItemAttributeSet(contentType: .content)
        attributes.title = preset.name
        attributes.contentDescription = "\(preset.beats)/4 · \(MetronomeEngine.subdivisionName(for: preset.sub))"
        let item = CSSearchableItem(uniqueIdentifier: preset.id.uuidString, domainIdentifier: domain, attributeSet: attributes)
        item.expirationDate = .distantFuture
        return item
    }

    /// 검색 결과를 눌러 들어왔을 때 그 패턴.
    static func preset(from activity: NSUserActivity, in presets: [AccentPreset]) -> AccentPreset? {
        let id = activity.userInfo?[CSSearchableItemActivityIdentifier] as? String
        return presets.first { $0.id.uuidString == id }
    }
}
