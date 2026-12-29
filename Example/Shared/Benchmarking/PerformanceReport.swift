import Foundation

/// The result of a performance run, written as JSON.
///
/// The Performance Lab of the app and the command line benchmarks share this format, so one tool can compare both.
struct PerformanceReport: Codable, Sendable, Equatable {
    enum Tool: String, Codable, Sendable {
        case performanceLab = "performance-lab"
        case benchmark
    }

    /// Increased whenever the meaning of a metric changes, because older numbers are not comparable afterwards.
    static let currentVersion = 1

    var version = Self.currentVersion
    var tool: Tool
    var date: Date

    /// How long the whole run took, in seconds.
    var duration: Double
    var environment: Environment
    var scenarios: [Scenario]
}

extension PerformanceReport {
    /// Everything that has to be equal, or at least known, to interpret the numbers.
    struct Environment: Codable, Sendable, Equatable {
        enum Configuration: String, Codable, Sendable {
            case debug
            case release
        }

        var platform: String

        /// The model identifier, for example `iPhone18,1`. For a simulator this is the simulated device.
        var device: String

        /// The model identifier of the Mac a simulator runs on.
        var simulatorHost: String?
        var isSimulator: Bool
        var osVersion: String
        var configuration: Configuration

        /// `real`, or `nil` if nothing was rendered. Reports from before the renderer existed contain `placeholder`.
        var renderer: String?

        /// The refresh rate of the screen during the run, or `nil` if nothing was displayed.
        var framesPerSecond: Double?

        /// Whether the app showed live numbers during the run, which itself needs main thread time.
        var showsLiveDisplay: Bool

        /// Describes the hardware that did the work.
        var deviceClass: String {
            guard isSimulator else { return "\(platform) on \(device)" }
            return "\(platform) simulator \(device) on \(simulatorHost ?? "an unknown Mac")"
        }
    }

    struct Scenario: Codable, Sendable, Equatable, Identifiable {
        var id: String
        var title: String
        var metrics: [Metric]

        /// Explains why a scenario has no or incomplete results.
        var note: String?
    }

    struct Metric: Codable, Sendable, Equatable, Identifiable {
        var id: String
        var title: String
        var value: Double
        var unit: Unit

        /// Whether a higher value counts as a regression when two reports are compared.
        var isTracked: Bool
    }

    enum Unit: String, Codable, Sendable {
        case microseconds = "µs"
        case milliseconds = "ms"
        case millisecondsPerSecond = "ms/s"
        case megabytes = "MB"
        case megabytesPerSecond = "MB/s"
        case framesPerSecond = "fps"
        case percent = "%"
        case count = ""

        /// Differences up to this value are noise, however large they are in relation to a tiny baseline.
        var noiseFloor: Double {
            switch self {
            case .microseconds: 1
            case .milliseconds: 0.1
            case .millisecondsPerSecond, .megabytesPerSecond, .framesPerSecond, .count: 1
            case .megabytes: 2
            case .percent: 10
            }
        }
    }
}

extension PerformanceReport {
    enum StorageError: Error, CustomStringConvertible {
        case readingFailed(any Error)
        case writingFailed(any Error)

        var description: String {
            // Errors of the system only have a readable text in their localized description.
            switch self {
            case let .readingFailed(error): "The report could not be read: \(error.localizedDescription)"
            case let .writingFailed(error): "The report could not be written: \(error.localizedDescription)"
            }
        }
    }

    static func decoded(from data: Data) throws(StorageError) -> PerformanceReport {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        do {
            return try decoder.decode(PerformanceReport.self, from: data)
        } catch {
            throw .readingFailed(error)
        }
    }

    static func read(from url: URL) throws(StorageError) -> PerformanceReport {
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            throw .readingFailed(error)
        }
        return try decoded(from: data)
    }

    func encoded() throws(StorageError) -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        do {
            return try encoder.encode(self) + Data("\n".utf8)
        } catch {
            throw .writingFailed(error)
        }
    }

    func write(to url: URL) throws(StorageError) {
        let data = try encoded()
        do {
            try data.write(to: url)
        } catch {
            throw .writingFailed(error)
        }
    }

    func write(to handle: FileHandle) throws(StorageError) {
        let data = try encoded()
        do {
            try handle.write(contentsOf: data)
        } catch {
            throw .writingFailed(error)
        }
    }
}

extension PerformanceReport.Metric {
    // MARK: - Public Properties
    /// The value with its unit. Small values get more digits, because the differences between them matter.
    var formattedValue: String {
        let digits = unit == .count ? 0 : value < 10 ? 2 : 1
        let number = value.formatted(.number.precision(.fractionLength(digits)).locale(Locale(identifier: "en_US")))
        return unit == .count ? number : "\(number) \(unit.rawValue)"
    }

    // MARK: - Methods
    /// Creates a metric that should not get higher.
    static func tracked(_ id: String, _ title: String, _ value: Double, _ unit: PerformanceReport.Unit) -> Self {
        Self(id: id, title: title, value: value, unit: unit, isTracked: true)
    }

    /// Creates a metric that is not compared, such as an outlier that differs from run to run.
    static func informative(_ id: String, _ title: String, _ value: Double, _ unit: PerformanceReport.Unit) -> Self {
        Self(id: id, title: title, value: value, unit: unit, isTracked: false)
    }
}
