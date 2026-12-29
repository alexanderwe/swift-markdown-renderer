import Foundation

extension PerformanceReport.Environment {
    // MARK: - Private Properties
    private static var configuration: Configuration {
        #if DEBUG
        .debug
        #else
        .release
        #endif
    }

    private static var isSimulator: Bool {
        #if targetEnvironment(simulator)
        true
        #else
        false
        #endif
    }

    private static var platform: String {
        #if os(iOS)
        "iOS"
        #elseif os(macOS)
        "macOS"
        #elseif os(tvOS)
        "tvOS"
        #elseif os(visionOS)
        "visionOS"
        #else
        "watchOS"
        #endif
    }

    private static var device: String {
        #if targetEnvironment(simulator)
        ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] ?? "unknown"
        #elseif os(macOS)
        systemValue("hw.model")
        #else
        systemValue("hw.machine")
        #endif
    }

    // MARK: - Methods
    /// Describes the device and the build this code runs on.
    static func current(
        renderer: String? = nil,
        framesPerSecond: Double? = nil,
        showsLiveDisplay: Bool = false,
    ) -> Self {
        let version = ProcessInfo.processInfo.operatingSystemVersion
        return Self(
            platform: platform,
            device: device,
            simulatorHost: isSimulator ? systemValue("hw.model") : nil,
            isSimulator: isSimulator,
            osVersion: "\(version.majorVersion).\(version.minorVersion).\(version.patchVersion)",
            configuration: configuration,
            renderer: renderer,
            framesPerSecond: framesPerSecond,
            showsLiveDisplay: showsLiveDisplay,
        )
    }

    private static func systemValue(_ name: String) -> String {
        var size = 0
        guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else { return "unknown" }
        var bytes = [UInt8](repeating: 0, count: size)
        guard sysctlbyname(name, &bytes, &size, nil, 0) == 0 else { return "unknown" }
        return String(decoding: bytes.prefix { $0 != 0 }, as: UTF8.self)
    }
}
