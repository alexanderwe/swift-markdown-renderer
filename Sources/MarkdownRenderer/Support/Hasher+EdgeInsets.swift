import SwiftUI

extension Hasher {
    /// SwiftUI only makes the insets `Equatable`.
    mutating func combine(_ insets: EdgeInsets) {
        combine(insets.top)
        combine(insets.leading)
        combine(insets.bottom)
        combine(insets.trailing)
    }
}
