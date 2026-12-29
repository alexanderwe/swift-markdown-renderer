import Accessibility
import SwiftUI
#if canImport(AppKit) && !targetEnvironment(macCatalyst)
import AppKit
#elseif canImport(UIKit)
import UIKit
#endif

/// Decides whether links are underlined if the theme does not.
///
/// Links differ from the text around them by their color only. That is not enough for everybody, and on tvOS nobody can see it,
/// because the standard tint is white there.
enum SystemLinkUnderline {
    // MARK: - Public Properties
    #if os(tvOS)
    static let isStandard = true
    #else
    static let isStandard = false
    #endif

    #if !os(watchOS)
    @MainActor static var isPreferredByUser: Bool {
        #if canImport(AppKit) && !targetEnvironment(macCatalyst)
        showsBorders || NSWorkspace.shared.accessibilityDisplayShouldDifferentiateWithoutColor
        #else
        isStandard || showsBorders || UIAccessibility.shouldDifferentiateWithoutColor
        #endif
    }
    #endif

    // MARK: - Private Properties
    #if !os(watchOS)
    /// Whether the user has turned on Button Shapes, which is called Show Borders in newer systems.
    @MainActor private static var showsBorders: Bool {
        if #available(iOS 26.1, macOS 26.1, tvOS 26.1, visionOS 26.1, *) {
            return AccessibilitySettings.showBordersEnabled
        }
        #if os(iOS)
        return UIAccessibility.buttonShapesEnabled
        #else
        return false
        #endif
    }
    #endif

    // MARK: - Methods
    #if !os(watchOS)
    /// Observes everything that can change ``isPreferredByUser``.
    @MainActor
    static func addObserver(_ observer: AnyObject, selector: Selector) {
        #if canImport(AppKit) && !targetEnvironment(macCatalyst)
        NSWorkspace.shared.notificationCenter.addObserver(
            observer,
            selector: selector,
            name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification,
            object: nil,
        )
        #else
        NotificationCenter.default.addObserver(
            observer,
            selector: selector,
            name: UIAccessibility.differentiateWithoutColorDidChangeNotification,
            object: nil,
        )
        #endif
        if #available(iOS 26.1, macOS 26.1, tvOS 26.1, visionOS 26.1, *) {
            let name = AccessibilitySettings.showBordersEnabledStatusDidChangeNotification
            NotificationCenter.default.addObserver(observer, selector: selector, name: name, object: nil)
        } else {
            #if os(iOS)
            let name = UIAccessibility.buttonShapesEnabledStatusDidChangeNotification
            NotificationCenter.default.addObserver(observer, selector: selector, name: name, object: nil)
            #endif
        }
    }
    #endif
}

extension MarkdownTheme.LinkUnderline {
    /// - Parameter automatic: What the system says.
    func isVisible(automatic: Bool) -> Bool {
        switch self {
        case .automatic: automatic
        case .always: true
        case .never: false
        }
    }
}

extension EnvironmentValues {
    /// Whether links are underlined if the theme does not decide it.
    var underlinesLinks: Bool {
        SystemLinkUnderline.isStandard || accessibilityShowBorders || accessibilityDifferentiateWithoutColor
    }
}
