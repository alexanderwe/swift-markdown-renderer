import SwiftUI

extension View {
    /// Tells people that they are looking at the placeholder or that a feature is missing.
    ///
    /// Nothing is shown once the renderer supports the feature.
    func rendererNotice(for feature: PreviewFeature = .formatting) -> some View {
        safeAreaBar(edge: .top) {
            if !feature.isAvailable {
                RendererNotice(feature: feature)
            }
        }
    }
}

private struct RendererNotice: View {
    let feature: PreviewFeature

    var body: some View {
        Label(text, systemImage: "hammer")
            .font(.footnote)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal)
            .padding(.vertical, 8)
            .accessibilityIdentifier("renderer-notice")
    }

    private var text: String {
        guard PreviewRenderer.kind == .real else {
            return feature == .formatting
                ? "Placeholder: this is plain text. The renderer is not connected yet."
                : "Not available yet: \(feature.rawValue). The placeholder only shows plain text."
        }
        return "Not available yet: \(feature.rawValue)."
    }
}
