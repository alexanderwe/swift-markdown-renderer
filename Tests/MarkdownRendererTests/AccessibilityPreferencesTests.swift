import MarkdownRendererCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

struct AccessibilityPreferencesTests {
    // MARK: - Methods
    @Test("Animated images only play on their own if all settings allow it", arguments: [
        (true, false, true), (true, true, false), (false, false, false), (false, true, false),
    ])
    func playsAnimatedImages(animatesImages: Bool, reducesMotion: Bool, expected: Bool) {
        let preferences = AccessibilityPreferences(reducesMotion: reducesMotion, animatesImages: animatesImages)
        #expect(preferences.playsAnimatedImages == expected)
    }

    #if !os(tvOS)
    @Test("Links are underlined if their color is not enough for the user", arguments: [
        (false, false, false), (true, false, true), (false, true, true),
    ])
    func underlinesLinks(showsBorders: Bool, differentiatesWithoutColor: Bool, expected: Bool) {
        let preferences = AccessibilityPreferences(
            showsBorders: showsBorders,
            differentiatesWithoutColor: differentiatesWithoutColor,
        )
        #expect(preferences.underlinesLinks == expected)
    }
    #endif

    #if !os(watchOS)
    @MainActor
    @Test("A view adopts new settings at once")
    func viewsAdoptNewSettings() {
        let view = MarkdownTextView(frame: CGRect(x: 0, y: 0, width: 300, height: 300))
        view.accessibilityPreferences = AccessibilityPreferences()
        let standard = view.controller.style.underlinesLinks
        #expect(standard == AccessibilityPreferences().underlinesLinks)
        view.accessibilityPreferences = AccessibilityPreferences(reducesMotion: true, showsBorders: true)
        #expect(view.controller.style.underlinesLinks)
        #expect(view.controller.attachments.accessibilityPreferences == view.accessibilityPreferences)
        view.accessibilityPreferences = AccessibilityPreferences()
        #expect(view.controller.style.underlinesLinks == standard)
    }

    @MainActor
    @Test("A new view has the settings of the device")
    func newViewsHaveTheSettingsOfTheDevice() {
        let view = MarkdownTextView(frame: .zero)
        #expect(view.accessibilityPreferences == .current)
        #expect(view.controller.attachments.accessibilityPreferences == .current)
        #expect(view.controller.style.underlinesLinks == AccessibilityPreferences.current.underlinesLinks)
    }
    #endif
}
