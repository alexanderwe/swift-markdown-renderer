import SwiftUI

/// Shows the current numbers on top of the content.
///
/// Drawing them needs main thread time as well, so unattended runs leave this view out.
struct LiveDisplay: View {
    // MARK: - Public Properties
    let runner: PerformanceRunner
    let stop: () -> Void

    // MARK: - Subviews
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(runner.currentScenario?.title ?? "Preparing…")
                    .font(.headline)
                Spacer()
                Button("Stop", action: stop)
            }
            if let values = runner.liveValues {
                Grid(alignment: .leading, horizontalSpacing: 20, verticalSpacing: 6) {
                    GridRow {
                        value("Frames/s", values.framesPerSecond, digits: 0)
                        value("Main thread", values.mainThreadTime, unit: "ms", digits: 1)
                        value("Longest frame", values.longestFrame, unit: "ms", digits: 1)
                    }
                    GridRow {
                        value("Missed", Double(values.missedFrames), digits: 0)
                        value("Hitches", values.hitchRatio, unit: "ms/s", digits: 1)
                        value("Memory", values.memory, unit: "MB", digits: 0)
                    }
                }
            } else {
                Text("There are no live values for this step.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
        .frame(maxWidth: 480)
        .background(.regularMaterial, in: .rect(cornerRadius: 20))
        .padding()
    }

    private func value(_ title: String, _ value: Double, unit: String = "", digits: Int) -> some View {
        VStack(alignment: .leading) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text("\(value, format: .number.precision(.fractionLength(digits))) \(unit)")
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
