import SwiftUI

extension RenderStyle {
    /// Collects the settings of a SwiftUI view.
    ///
    /// The resolved font already contains modifiers such as `bold()`, `fontDesign(_:)` and `dynamicTypeSize(_:)`.
    init(_ environment: EnvironmentValues) {
        self.init(font: environment.font, fontContext: environment.fontResolutionContext)
        theme = environment.markdownTheme
        lineSpacing = environment.lineSpacing
        alignment = environment.multilineTextAlignment
        layoutDirection = environment.layoutDirection
        underlinesLinks = environment.accessibilityPreferences.underlinesLinks
        tableLayout = environment.markdownTableLayout
        tableStyle = environment.markdownTableStyle
        codeBlockStyle = environment.markdownCodeBlockStyle
    }
}
