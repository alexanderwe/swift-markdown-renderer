import SwiftUI

/// The screens of the app. The raw value is the name for the `-screen` launch argument.
enum Screen: String, Identifiable, Hashable {
    case gallery
    case chat
    case longList = "long-list"
    case selection
    case customization
    case platformViews = "platform-views"
    case performance

    #if os(tvOS)
    /// There is no text selection on tvOS.
    static let features: [Screen] = [.gallery, .chat, .longList, .customization, .platformViews]
    #else
    static let features: [Screen] = [.gallery, .chat, .longList, .selection, .customization, .platformViews]
    #endif

    var id: Self { self }

    var title: String {
        switch self {
        case .gallery: "Gallery"
        case .chat: "Chat"
        case .longList: "Long List"
        case .selection: "Selection"
        case .customization: "Customization"
        #if os(macOS)
        case .platformViews: "AppKit"
        #else
        case .platformViews: "UIKit"
        #endif
        case .performance: "Performance Lab"
        }
    }

    var systemImage: String {
        switch self {
        case .gallery: "square.grid.2x2"
        case .chat: "bubble.left.and.bubble.right"
        case .longList: "list.bullet"
        case .selection: "selection.pin.in.out"
        case .customization: "paintbrush"
        case .platformViews: "macwindow"
        case .performance: "speedometer"
        }
    }

    @MainActor @ViewBuilder var content: some View {
        switch self {
        case .gallery: GalleryScreen()
        case .chat: ChatScreen()
        case .longList: LongListScreen()
        case .selection: SelectionScreen()
        case .customization: CustomizationScreen()
        case .platformViews: PlatformViewsScreen()
        case .performance: PerformanceLabScreen()
        }
    }
}
