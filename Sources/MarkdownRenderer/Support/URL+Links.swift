import Foundation

extension URL {
    // MARK: - Public Properties
    /// Whether the system opens a link if the app does not decide about it.
    ///
    /// A click on a link to a file or a file server starts an app or connects to that server, and its text can claim to be
    /// something else.
    var isOpenedByDefault: Bool {
        guard !isFileURL else { return false }
        return scheme.map { !Self.fileServerSchemes.contains($0.lowercased()) } ?? true
    }

    // MARK: - Private Properties
    /// Opening one of these on a Mac mounts a volume, and can send the name of the user to the server.
    private static let fileServerSchemes: Set = ["smb", "cifs", "afp", "nfs", "ftp", "ftps"]
}
