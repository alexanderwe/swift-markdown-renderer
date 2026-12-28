import SwiftUI

extension ToolbarContent {
    /// Removes the glass that the toolbar draws behind an item.
    ///
    /// A segmented control brings its own glass. With both, there are two outlines on top of each other.
    func withoutToolbarBackground() -> some ToolbarContent {
        #if os(iOS)
        sharedBackgroundVisibility(.hidden)
        #else
        self
        #endif
    }
}
