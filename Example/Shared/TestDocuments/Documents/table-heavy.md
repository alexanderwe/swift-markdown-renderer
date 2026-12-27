# Tables

## Two columns

| Key | Value |
|-----|-------|
| Name | Markdown |
| Year | 2004 |

## Alignment

| Left | Center | Right | Default |
|:-----|:------:|------:|---------|
| a | b | 1 | c |
| longer text | longer text | 1,000 | longer text |
| ä | 🙂 | 1,000,000 | – |

## Formatted cells

| Syntax | Example | Result |
|:-------|:--------|:-------|
| Strong | `**text**` | **text** |
| Emphasis | `*text*` | *text* |
| Strikethrough | `~~text~~` | ~~text~~ |
| Code | `` `text` `` | `text` |
| Link | `[text](https://example.com)` | [text](https://example.com) |
| Math | `$x^2$` | $x^2$ |
| Escaped pipe | `a \| b` | a \| b |

## Many columns

| City | Jan | Feb | Mar | Apr | May | Jun | Jul | Aug | Sep | Oct | Nov | Dec |
|:-----|----:|----:|----:|----:|----:|----:|----:|----:|----:|----:|----:|----:|
| Berlin | 1 | 2 | 6 | 11 | 16 | 19 | 21 | 20 | 16 | 11 | 5 | 2 |
| Lisbon | 12 | 13 | 15 | 16 | 18 | 21 | 24 | 24 | 23 | 19 | 15 | 12 |
| Oslo | −3 | −3 | 1 | 6 | 12 | 16 | 18 | 17 | 12 | 6 | 1 | −3 |
| Singapore | 27 | 27 | 28 | 28 | 29 | 28 | 28 | 28 | 28 | 28 | 27 | 27 |
| Sydney | 23 | 23 | 22 | 19 | 16 | 13 | 13 | 14 | 16 | 18 | 20 | 22 |

## Long text in cells

| Option | When to use it | When to avoid it |
|:-------|:---------------|:-----------------|
| Lazy stack | The rows have different heights and there are more of them than fit on the screen. The stack only creates the rows that are visible. | There are only a few rows. A normal stack knows all sizes in advance, which makes scrolling to a position more precise. |
| Table view | You need swipe actions, reordering or selection as the system provides them. | The rows need a completely custom look, because you would work against the defaults all the time. |

## Many rows

| Number | Square | Cube | Is prime |
|-------:|-------:|-----:|:--------:|
| 1 | 1 | 1 | |
| 2 | 4 | 8 | ✓ |
| 3 | 9 | 27 | ✓ |
| 4 | 16 | 64 | |
| 5 | 25 | 125 | ✓ |
| 6 | 36 | 216 | |
| 7 | 49 | 343 | ✓ |
| 8 | 64 | 512 | |
| 9 | 81 | 729 | |
| 10 | 100 | 1,000 | |
| 11 | 121 | 1,331 | ✓ |
| 12 | 144 | 1,728 | |
| 13 | 169 | 2,197 | ✓ |
| 14 | 196 | 2,744 | |
| 15 | 225 | 3,375 | |
| 16 | 256 | 4,096 | |
| 17 | 289 | 4,913 | ✓ |
| 18 | 324 | 5,832 | |
| 19 | 361 | 6,859 | ✓ |
| 20 | 400 | 8,000 | |

## Unusual tables

A table with a header only:

| One | Two | Three |
|-----|-----|-------|

Rows with too few and too many cells:

| A | B | C |
|---|---|---|
| 1 |
| 1 | 2 | 3 | 4 |
| | empty first cell | |

A single column:

| Fruit |
|:-----:|
| Apple |
| Pear |

A table in a list:

- Prices

  | Size | Price |
  |:-----|------:|
  | S | 10 € |
  | M | 12 € |

- Delivery is free

> A table in a quote:
>
> | A | B |
> |---|---|
> | 1 | 2 |

A word that is too long for any column:

| Word | Meaning |
|:-----|:--------|
| Donaudampfschifffahrtsgesellschaftskapitänsmützenabzeichen | A badge on the cap of a captain |
| https://example.com/a/very/long/address/without/any/space/that/could/be/used/to/wrap/the/line | An address |
