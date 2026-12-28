import Foundation

/// A part of the library that does not work yet. The screens that need it say so.
///
/// Remove a case as soon as it works. The compiler then finds everything that has to change.
enum PlannedFeature: String, CaseIterable {
    case copying = "copy buttons"
    case images
}

extension [PlannedFeature] {
    /// The explanation to show, or `nil` if everything works.
    var notice: String? {
        isEmpty ? nil : "Not available yet: \(map(\.rawValue).formatted(.list(type: .and).locale(Locale(identifier: "en"))))."
    }
}

extension GalleryPage {
    /// What this page cannot show yet.
    var plannedFeatures: [PlannedFeature] {
        switch self {
        #if !os(watchOS)
        case .codeBlocks: [.copying]
        #endif
        case .images: [.images]
        default: []
        }
    }
}
