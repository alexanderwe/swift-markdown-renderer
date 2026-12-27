import Testing
@testable import markdown_benchmark

struct CommandTests {
    @Test
    func runIsTheDefault() throws {
        #expect(try Command(arguments: []) == .run(Command.RunOptions()))
    }

    @Test
    func readsRunOptions() throws {
        let command = try Command(arguments: ["run", "--json", "-", "--filter", "parse", "--seconds", "0.5"])
        #expect(command == .run(Command.RunOptions(jsonPath: "-", filter: "parse", seconds: 0.5)))
    }

    @Test
    func readsCompareOptions() throws {
        #expect(try Command(arguments: ["compare", "a.json"]) == .compare(baseline: "a.json", current: nil, tolerance: 0.15))
        #expect(
            try Command(arguments: ["compare", "a.json", "b.json", "--tolerance", "5"])
                == .compare(baseline: "a.json", current: "b.json", tolerance: 0.05),
        )
    }

    @Test(arguments: [["unknown"], ["run", "--seconds", "0"], ["run", "--json"], ["compare"], ["compare", "a", "b", "c"]])
    func refusesInvalidArguments(_ arguments: [String]) {
        #expect(throws: Command.UsageError.self) { try Command(arguments: arguments) }
    }
}

struct SamplesTests {
    @Test
    func percentilesAreMeasuredValues() {
        let samples = Samples([4, 1, 3, 2])
        #expect(samples.median == 2)
        #expect(samples.percentile(95) == 4)
        #expect(samples.percentile(0) == 1)
        #expect(Samples().median == 0)
    }
}
