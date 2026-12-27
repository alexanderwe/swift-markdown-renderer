```swift
struct Greeting: View {
    let name: String

    var body: some View {
        Text("Hello, \(name)!")
    }
}
```

A block without a language:

```
No language, no label.
```

A line that is too long for the screen:

```sh
xcodebuild test -scheme MarkdownDemo -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -resultBundlePath /tmp/result.xcresult
```
