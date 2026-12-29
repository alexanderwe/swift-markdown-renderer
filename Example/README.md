# Markdown Demo

A sample app for iOS, iPadOS, macOS, tvOS, visionOS and watchOS. It shows every feature of the library on its own screen and measures its performance.

## Screens

| Screen | What it shows | Where to look |
|---|---|---|
| Gallery | Every Markdown feature on its own page, and long test documents. Each page can also show its source | `GalleryScreen` |
| Chat | An answer that arrives piece by piece, with several animations for new text. The history can have 10,000 messages | `ChatScreen`, `StreamingReply` |
| Long List | One document with up to 10,000 list items | `LongListScreen` |
| Selection | Selecting text from code, reading what the user has selected, and commands of the app in the menu for it. Not on tvOS | `SelectionScreen` |
| Find | Finding text in a whole conversation, also in messages that are not on screen, with several colors and shapes for the highlights. Not on tvOS | `FindScreen`, `HighlightOptions` |
| Customization | Themes, table styles, the colors of code, a streaming animation of its own, highlights, the commands of the app and of the system in the menu for selected text, links, images, and views of its own for a chart in a code block and for the HTML element `details`. The options are in an inspector, which is a sheet on an iPhone | `CustomizationScreen`, `CustomizationOptions`, `HighlightOptions`, `ChartBlock`, `DetailsBlock` |
| UIKit or AppKit | The SwiftUI view in the cells of a table view, and `MarkdownTextView` with Auto Layout, a delegate, a command in the menu for selected text and, on iOS, the find bar of the system | `MessageTable`, `TextViewExample`, `TextFindSession` |
| Performance Lab | See below | `PerformanceRunner` |

The watchOS app shows the pages of the gallery, the test documents and a streaming answer.

## Run the app

Open `MarkdownDemo.xcodeproj` and choose a scheme:

| Scheme | Purpose |
|---|---|
| `MarkdownDemo` | The app for all platforms except watchOS, and the UI tests |
| `MarkdownDemoWatch` | The watchOS app |
| `Performance Lab` | The app as a Release build without a debugger, opened at the Performance Lab |

For a real device, select your team under *Signing & Capabilities*. The project contains none.

Launch arguments open a certain place directly, for example to take screenshots with a script:

- `-screen <name>` opens a screen: `gallery`, `chat`, `long-list`, `selection`, `find`, `customization`, `platform-views` or `performance`.
- `-screen gallery -page <name>` opens a page of the gallery, such as `code-blocks` or `long-answer`. The names are the raw values of `GalleryPage` and `TestDocument`. The watchOS app only needs `-page`. On tvOS, the list stays visible behind a page that was opened this way.
- `-screen find -query <text>` looks for a text at once.
- `-screen customization -highlights <name>` highlights some words: `Automatic`, `Prominent` or `Custom`.
- `-screen customization -syntaxColors <name>` chooses the colors of code: `Standard`, `Custom` or `Off`.
- `-screen customization -images <name>` chooses an image loader: `Standard`, `Slow`, `"Always fails"` or another raw value of `DemoImageSource`.

## Performance Lab

Start it on the screen *Performance Lab*, or let it run unattended. It then runs all scenarios, writes a JSON report and quits. A run takes about two minutes.

```sh
# macOS. The window stays in front and the screen must be unlocked, because a hidden window gets no frames.
MarkdownDemo.app/Contents/MacOS/MarkdownDemo -perf-run report.json

# Simulator
xcrun simctl launch --console-pty <udid> com.test.MarkdownDemo -perf-run /tmp/report.json

# Device. A relative path ends up in the documents folder of the app.
xcrun devicectl device process launch --console --device <device> com.test.MarkdownDemo -perf-run stdout
```

Add `-perf-scenarios first-display,scrolling-list` to run only some of them, for example while working on a certain problem. The names are the IDs in the report. Add `-perf-highlighting off` to leave code in one color, and compare both reports to see what the colors cost.

The exit code is 0 for a complete report, 1 if it could not be written and 2 if a scenario failed. A failed scenario has a `note` instead of metrics.

**For numbers that count:** use a Release build on a real device, without a debugger, with a charged battery and Low Power Mode turned off. Do not touch the device, and do not take screenshots during a run. A simulator uses the processor of the Mac, so its numbers say nothing about a device.

**Look at the control first.** It contains no Markdown, so if it changed between two runs, the device was busy and the other differences mean nothing either. On a simulator, two runs of the same build differed by up to 40 % while other work was going on.

### Scenarios

| Scenario | What happens |
|---|---|
| Control | Scrolls 10,000 rows with one word and no Markdown. This is what the lab and a lazy stack cost without the renderer |
| First Display | Shows 12 different, already parsed messages of 20 KB, and then 12 others after `prepareLayout(width:in:)` |
| 1 MB Document | Parses and shows a new document three times |
| Streaming | Appends to a 10 KB answer with 30, 100 and 400 tokens per second, at most once per frame |
| Streaming Code | Appends 100 tokens per second to a block of Swift that already has about 700 lines |
| Scrolling 10,000 Messages | Scrolls with 4,000 points per second: down from the start, down from the middle, up from the end |
| Scrolling a Long List | The same in one document with 5,000 list items |
| Scrolling Code | The same in one document with 1,500 different code blocks |

Every document has a different text, so a layout cache cannot make the first display look faster than it is.

### What the numbers mean

| Number | How it is measured | What it does not tell |
|---|---|---|
| Main thread | Time between waking up and falling asleep of the main run loop, including the commit to the render server | It is elapsed time. Other busy apps make it longer |
| Main thread per update | All main thread time from one update until the next one, so delayed work counts as well | Includes the display link, about 0.1 ms per frame |
| Until visible | From the request until the content has been sent to the render server | The screen shows it one or two frames later |
| Frame time | Time between two calls of a display link that asks for the highest frame rate | |
| Hitch time per second | How much later than expected frames came, per second of scrolling. Apple considers less than 5 ms/s good and more than 10 ms/s critical | Only delays caused by the app. For delays in the render server, use the template *Animation Hitches* in Instruments |
| Memory | The physical footprint, as in Xcode | It is read every 30 frames, so short peaks can be missed. The system may still hold memory of the previous scenario |
| Largest empty area | The largest part of the screen height without any content, right after the last frame | On macOS the views are drawn again for this, so it finds missing but not late content |
| Reused and new layouts | How often the renderer found the layout of a block in its cache, and how often it had to create one | One block can be counted several times, for example if a stack asks for its size more than once |

Drawing nothing is very fast. The lab therefore looks at the screen after every step, outside of the measured time, and rejects a scenario if more than 60 % of the screen is empty.

The live display needs main thread time as well. Unattended runs leave it out.

In Instruments, scenarios, updates, jumps and hitches appear under *Points of Interest*.

### Targets

Measured on an iPhone 11 or the oldest device available:

| Scenario | Number | Target |
|---|---|---|
| First Display | Main thread, median | ≤ 8 ms |
| 1 MB Document | Until visible, median | < 100 ms |
| Streaming | Main thread per update, 95 % | ≤ 4 ms |
| Scrolling | Hitch time per second | No more than in the control |

## Benchmarks

A command line tool for everything that needs no screen. At the moment that is parsing.

```sh
cd Benchmarks
swift run -c release markdown-benchmark run --json new.json
swift run -c release markdown-benchmark compare Baselines/<your Mac>.json new.json --tolerance 15
swift test
```

`compare` also accepts reports of the Performance Lab. It exits with 1 if a tracked value is more than the tolerance above the baseline or is missing, and with 2 if the reports cannot be compared: Debug builds, different devices, renderers or refresh rates. Without a second report it measures the current code.

A baseline only works on the same model of Mac. `Baselines` contains one for the parser as it was when the benchmarks were added. Replace it on purpose, and not because a comparison failed.
