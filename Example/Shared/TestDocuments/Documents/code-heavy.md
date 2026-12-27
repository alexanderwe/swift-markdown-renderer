# Code

## Swift

```swift
@MainActor
@Observable
final class Counter {
    private(set) var value = 0

    /// Adds one and returns the new value.
    @discardableResult
    func increment() -> Int {
        value += 1
        return value
    }
}
```

## Python

```python
from dataclasses import dataclass

@dataclass
class Point:
    x: float
    y: float

    def distance(self, other: "Point") -> float:
        return ((self.x - other.x) ** 2 + (self.y - other.y) ** 2) ** 0.5
```

## JavaScript

```js
const debounce = (callback, delay) => {
  let timer;
  return (...values) => {
    clearTimeout(timer);
    timer = setTimeout(() => callback(...values), delay);
  };
};
```

## Shell

```sh
#!/usr/bin/env bash
set -euo pipefail

for file in *.md; do
  printf '%s\t%s\n' "$(wc -c < "$file")" "$file"
done | sort -rn
```

## JSON

```json
{
  "name": "example",
  "versions": [1, 2, 3],
  "nested": { "isEnabled": true, "limit": null }
}
```

## Diff

```diff
-let limit = 10
+let limit = 20
 let names = entries.prefix(limit)
```

## Without a language

```
┌──────────┐     ┌──────────┐
│  Parser  │ ──▶ │  Layout  │
└──────────┘     └──────────┘
```

## Indented

    This block has no fence.
        It keeps its indentation.

## A very long line

```swift
let message = "This line is much longer than any screen is wide, so the block has to scroll horizontally or wrap the text, and neither the background nor the copy button may move while that happens." // The comment makes it even longer.
```

## Unusual fences

~~~markdown
A fence made of tildes can contain backticks:

```swift
let answer = 42
```
~~~

````
Four backticks can contain three: ```
````

```swift title="Example.swift" {1,3}
let one = 1
let two = 2
let three = 3
```

An empty block:

```swift
```

A block with empty lines at the start and the end:

```

middle

```

## A long file

```swift
import Foundation

/// Splits a string into tokens.
struct Tokenizer {
    enum Token: Equatable {
        case identifier(String)
        case number(Double)
        case symbol(Character)
    }

    enum Failure: Error {
        case unexpectedCharacter(Character, offset: Int)
        case invalidNumber(String)
    }

    private let characters: [Character]
    private var position = 0

    init(_ source: String) {
        characters = Array(source)
    }

    mutating func tokens() throws -> [Token] {
        var result: [Token] = []
        while let token = try next() {
            result.append(token)
        }
        return result
    }

    private mutating func next() throws -> Token? {
        skipWhitespace()
        guard position < characters.count else { return nil }

        let character = characters[position]
        if character.isLetter || character == "_" {
            return .identifier(read { $0.isLetter || $0.isNumber || $0 == "_" })
        }
        if character.isNumber {
            let text = read { $0.isNumber || $0 == "." }
            guard let value = Double(text) else {
                throw Failure.invalidNumber(text)
            }
            return .number(value)
        }
        if "+-*/()=<>{}[],.;:".contains(character) {
            position += 1
            return .symbol(character)
        }
        throw Failure.unexpectedCharacter(character, offset: position)
    }

    private mutating func skipWhitespace() {
        while position < characters.count, characters[position].isWhitespace {
            position += 1
        }
    }

    private mutating func read(while condition: (Character) -> Bool) -> String {
        let start = position
        while position < characters.count, condition(characters[position]) {
            position += 1
        }
        return String(characters[start ..< position])
    }
}
```
