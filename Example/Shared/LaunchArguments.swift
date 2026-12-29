import SwiftUI

/// Reads arguments such as `-screen chat`, with which a script can open a certain screen.
enum LaunchArguments {
    // MARK: - Public Properties
    /// The page of the gallery that was requested with `-page <name>`.
    static var page: NavigationPath {
        var path = NavigationPath()
        guard let name = value(of: "-page") else { return path }
        if let page = GalleryPage(rawValue: name) {
            path.append(page)
        } else if let document = TestDocument(rawValue: name) {
            path.append(document)
        }
        return path
    }

    // MARK: - Methods
    static func value(of name: String) -> String? {
        let arguments = CommandLine.arguments
        guard let index = arguments.firstIndex(of: name) else { return nil }
        return arguments.dropFirst(index + 1).first
    }
}
