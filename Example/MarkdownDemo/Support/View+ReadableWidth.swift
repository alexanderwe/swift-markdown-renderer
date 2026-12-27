import SwiftUI

extension View {
    /// Limits the width of long texts on large screens and centers them.
    func readableWidth() -> some View {
        #if os(tvOS)
        let maximumWidth: CGFloat = 1300
        #else
        let maximumWidth: CGFloat = 720
        #endif
        return frame(maxWidth: maximumWidth, alignment: .leading)
            .frame(maxWidth: .infinity)
    }
}
