/// Random numbers that are the same in every test run.
struct SeededGenerator: RandomNumberGenerator {
    // MARK: - Private Properties
    private var state: UInt64

    // MARK: - Initializers
    init(seed: UInt64) {
        self.state = seed
    }

    // MARK: - Methods
    mutating func next() -> UInt64 {
        // SplitMix64
        state &+= 0x9E37_79B9_7F4A_7C15
        var value = state
        value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
        value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
        return value ^ (value >> 31)
    }
}

extension String {
    /// Splits the string at random positions, which can be in the middle of a character or line ending.
    func randomPieces(maximumLength: Int, using generator: inout some RandomNumberGenerator) -> [String] {
        var pieces: [String] = []
        var rest = Substring(self).unicodeScalars
        while !rest.isEmpty {
            let length = Int.random(in: 1 ... maximumLength, using: &generator)
            pieces.append(String(rest.prefix(length)))
            rest = rest.dropFirst(length)
        }
        return pieces
    }
}
