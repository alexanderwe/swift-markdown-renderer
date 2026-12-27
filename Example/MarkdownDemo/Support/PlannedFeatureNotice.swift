import SwiftUI

extension View {
    /// Tells people at the top of a screen what does not work yet.
    func notice(for features: [PlannedFeature]) -> some View {
        safeAreaBar(edge: .top) {
            if let notice = features.notice {
                Label(notice, systemImage: "hammer")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal)
                    .padding(.vertical, 8)
                    .accessibilityIdentifier("planned-features")
            }
        }
    }
}
