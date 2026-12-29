These languages have colors if the package trait `SyntaxHighlighting` is turned on.

```swift
/// Loads the profile of a person.
@MainActor
func loadProfile(id: Int, retries: Int = 3) async throws -> Profile {
    guard id > 0 else { throw LoadingError.invalidID }
    let (data, _) = try await URLSession.shared.data(from: url(for: "users/\(id)"))
    return try JSONDecoder().decode(Profile.self, from: data)
}
```

```python
from dataclasses import dataclass

@dataclass
class Point:
    """A position on the map."""
    x: float = 0.0
    y: float = 0.0

    def distance(self, other: "Point") -> float:
        return ((self.x - other.x) ** 2 + (self.y - other.y) ** 2) ** 0.5  # Pythagoras

print(f"Distance: {Point(3, 4).distance(Point()):.2f}\n")
```

```js
// Counts how often each word occurs.
const count = (text) =>
  text.split(/\s+/).reduce((all, word) => {
    all[word] = (all[word] ?? 0) + 1;
    return all;
  }, {});

console.log(`Words: ${Object.keys(count("a b a")).length}`);
```

```tsx
type Props = { name: string; count?: number };

export function Greeting({ name, count = 1 }: Props) {
  return <p className="greeting">Hello, {name}! {count > 1 && "Again."}</p>;
}
```

```java
public final class Counter {
    private static final int LIMIT = 100;
    private int value;

    @Override
    public String toString() {
        return "Counter: " + Math.min(value, LIMIT) + '\n';
    }
}
```

```go
package main

import "fmt"

// Greet says hello a few times.
func Greet(name string, times int) error {
	for i := 0; i < times; i++ {
		fmt.Printf("%d: Hello, %s!\n", i, name)
	}
	return nil
}
```

```rust
#[derive(Debug, Clone)]
struct Point { x: f64, y: f64 }

impl Point {
    /// The distance to the origin.
    fn length(&self) -> f64 { (self.x * self.x + self.y * self.y).sqrt() }
}

fn main() { println!("{:?}", Point { x: 3.0, y: 4.0 }.length()); }
```

```ruby
class Greeter
  attr_reader :name

  def initialize(name = "world")
    @name = name
  end

  # Says hello.
  def greet = puts("Hello, #{name}!")
end
```

```c
#include <stdio.h>
#define LIMIT 10

/* Prints the squares. */
int main(void) {
    for (int i = 0; i < LIMIT; i++) {
        printf("%d\n", i * i);
    }
    return 0;
}
```

```sh
#!/bin/bash
# Creates a folder for every argument.
for name in "$@"; do
  if [ ! -d "$name" ]; then
    mkdir -p "$name" && echo "Created ${name}"
  fi
done
```

```html
<!-- CSS and JavaScript in HTML have colors, too. -->
<style>
  .card { color: #1f5fb0; padding: 8px; }
</style>
<div class="card" id="greeting">Hello &amp; welcome</div>
<script>
  document.getElementById("greeting").hidden = false;
</script>
```

```css
/* A card with rounded corners. */
@media (min-width: 600px) {
  .card:hover > a {
    border-radius: 12px;
    background: rgb(240 240 245 / 80%) !important;
  }
}
```

```json
{
  "name": "Desk lamp",
  "price": 39.5,
  "inStock": true,
  "tags": ["light", "office"],
  "discount": null
}
```

```yaml
# Runs the tests.
name: Test
on: [push]
jobs:
  test:
    runs-on: macos-26
    timeout-minutes: 10
    steps:
      - run: "swift test"
```

```toml
# The settings of the server.
title = "Example"

[server]
port = 8080
enabled = true
started = 2026-01-31T08:00:00Z
```

```diff
@@ -1,3 +1,3 @@
 struct Greeting {
-    let text = "Hello"
+    let text = "Good morning"
 }
```

Other languages stay as they are:

```sql
SELECT name, price FROM products WHERE price < 40;
```
