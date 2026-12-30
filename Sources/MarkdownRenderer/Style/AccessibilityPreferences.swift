import Accessibility
import SwiftUI
#if canImport(AppKit) && !targetEnvironment(macCatalyst)
import AppKit
#elseif canImport(UIKit)
import UIKit
#endif

/// The accessibility settings of the device that change how a document looks and moves.
///
/// Use ``current`` to read the latest values. Each view keeps a copy, so when the system reports a change, the view can tell
/// whether it makes a difference for its document.
struct AccessibilityPreferences: Sendable, Hashable {
    // MARK: - Public Properties
    var reducesMotion = false
    /// Whether the user has left Auto-Play Animated Images turned on. To find out if an image should move, use
    /// ``playsAnimatedImages`` instead, which also respects ``reducesMotion``.
    var animatesImages = true
    /// Whether the user has turned on Button Shapes, which is called Show Borders in newer systems.
    var showsBorders = false
    var differentiatesWithoutColor = false

    /// Whether animated images start on their own. If they do not, the user can still play each one with its button.
    var playsAnimatedImages: Bool { animatesImages && !reducesMotion }

    /// Whether links are underlined if the theme does not decide it.
    ///
    /// Links differ from the text around them by their color only. That is not enough for everybody, and on tvOS nobody can see
    /// it, because the standard tint is white there.
    var underlinesLinks: Bool {
        #if os(tvOS)
        true
        #else
        showsBorders || differentiatesWithoutColor
        #endif
    }

    #if !os(watchOS)
    @MainActor static var current: AccessibilityPreferences {
        #if canImport(AppKit) && !targetEnvironment(macCatalyst)
        let workspace = NSWorkspace.shared
        let (reducesMotion, differentiatesWithoutColor) = (
            workspace.accessibilityDisplayShouldReduceMotion,
            workspace.accessibilityDisplayShouldDifferentiateWithoutColor,
        )
        #else
        let (reducesMotion, differentiatesWithoutColor) = (
            UIAccessibility.isReduceMotionEnabled,
            UIAccessibility.shouldDifferentiateWithoutColor,
        )
        #endif
        return AccessibilityPreferences(
            reducesMotion: reducesMotion,
            animatesImages: AccessibilitySettings.animatedImagesEnabled,
            showsBorders: systemShowsBorders,
            differentiatesWithoutColor: differentiatesWithoutColor,
        )
    }

    // MARK: - Private Properties
    @MainActor private static var systemShowsBorders: Bool {
        if #available(iOS 26.1, macOS 26.1, tvOS 26.1, visionOS 26.1, *) {
            return AccessibilitySettings.showBordersEnabled
        }
        #if os(iOS)
        return UIAccessibility.buttonShapesEnabled
        #else
        return false
        #endif
    }

    // MARK: - Methods
    /// Calls a method when one of the settings may have changed, so that you can read ``current`` again.
    @MainActor
    static func addObserver(_ observer: AnyObject, selector: Selector) {
        var names = [AccessibilitySettings.animatedImagesEnabledDidChangeNotification]
        if #available(iOS 26.1, macOS 26.1, tvOS 26.1, visionOS 26.1, *) {
            names.append(AccessibilitySettings.showBordersEnabledStatusDidChangeNotification)
        } else {
            #if os(iOS)
            names.append(UIAccessibility.buttonShapesEnabledStatusDidChangeNotification)
            #endif
        }
        #if canImport(AppKit) && !targetEnvironment(macCatalyst)
        NSWorkspace.shared.notificationCenter.addObserver(
            observer,
            selector: selector,
            name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification,
            object: nil,
        )
        #else
        names.append(UIAccessibility.reduceMotionStatusDidChangeNotification)
        names.append(UIAccessibility.differentiateWithoutColorDidChangeNotification)
        #endif
        for name in names {
            NotificationCenter.default.addObserver(observer, selector: selector, name: name, object: nil)
        }
    }
    #endif
}

extension EnvironmentValues {
    var accessibilityPreferences: AccessibilityPreferences {
        AccessibilityPreferences(
            reducesMotion: accessibilityReduceMotion,
            animatesImages: accessibilityPlayAnimatedImages,
            showsBorders: accessibilityShowBorders,
            differentiatesWithoutColor: accessibilityDifferentiateWithoutColor,
        )
    }
}
