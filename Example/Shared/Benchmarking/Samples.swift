/// Values collected while measuring, for example the duration of every frame.
struct Samples: Sendable {
    // MARK: - Public Properties
    private(set) var values: [Double] = []

    var isEmpty: Bool { values.isEmpty }
    var count: Int { values.count }
    var total: Double { values.reduce(0, +) }
    var maximum: Double { values.max() ?? 0 }
    var median: Double { percentile(50) }

    // MARK: - Initializers
    /// Reserves the memory up front, so that recording a value does not allocate in the middle of a measurement.
    init(capacity: Int = 0) {
        values.reserveCapacity(capacity)
    }

    init(_ values: [Double]) {
        self.values = values
    }

    // MARK: - Methods
    mutating func append(_ value: Double) {
        values.append(value)
    }

    /// Returns the smallest value that is at least as large as the given share of all values.
    ///
    /// The result is always a value that was measured, never one interpolated between two of them.
    func percentile(_ percentage: Double) -> Double {
        guard !values.isEmpty else { return 0 }
        let sorted = values.sorted()
        let rank = Int((percentage / 100 * Double(sorted.count)).rounded(.up))
        return sorted[min(max(rank, 1), sorted.count) - 1]
    }
}
