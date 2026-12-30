# Benchmarks

How fast the library parses, shows and scrolls Markdown, and how you can measure it yourself.

## Results

| Task | Result |
|---|---|
| Parse a 20 KB document | 0.35 ms |
| Parse a 1 MB document | 17 ms |
| Parse and show a 1 MB document | 67 ms |
| Show a 20 KB message that is already parsed | 25 ms |
| Scroll through 10,000 messages at 4,000 points per second | 120 fps, with at least 99 % of the frames on time |

These are median values from release builds on a Mac with an M5 Pro, macOS 27 and a 120 Hz display. Other devices give different results.

The parsing times come from the command line tool in this folder. Everything that needs a screen is measured by the [Performance Lab](../Example/README.md#performance-lab) of the sample app.

## Run the benchmarks

The command line tool measures everything that doesn't need a screen, which currently means parsing. Run it in this folder:

```sh
swift run -c release markdown-benchmark run --json new.json
swift run -c release markdown-benchmark compare Baselines/<your Mac>.json new.json --tolerance 15
swift test
```

`compare` also accepts reports of the Performance Lab. It exits with 1 if a tracked value is more than the tolerance above the baseline or is missing, and with 2 if the reports can't be compared: Debug builds, different devices, renderers or refresh rates. Without a second report, it measures the current code.

A baseline only works on the same model of Mac. `Baselines` contains one for the parser as it was when the benchmarks were added. Replace it when the parser has really changed, not to make a failed comparison pass.
