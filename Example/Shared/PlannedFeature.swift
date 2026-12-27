import Foundation

/// A part of the library that does not work yet. The screens that need it say so.
///
/// Remove a case as soon as it works. The compiler then finds everything that has to change.
enum PlannedFeature: String, CaseIterable {
    case tables = "columns and lines of tables"
    case scrolling = "scrolling wide code and tables"
    case copying = "a button to copy code"
    case images
    case formulas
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
        case .codeBlocks: [.scrolling, .copying]
        case .tables: [.tables]
        case .wideTables: [.tables, .scrolling]
        #endif
        case .images: [.images]
        case .math: [.formulas]
        default: []
        }
    }
}
