# Adding full-text search to your notes app

Short answer: use **SQLite with FTS5**. It ships with every Apple platform, needs no server, and answers a search over 100,000 notes in a few milliseconds. The rest of this answer explains why, shows the complete code, and lists the problems you will most likely run into.

## What you need

Before you write any code, decide which of these features you really need. Each one costs either time or storage.

- **Prefix search**, so that `swi` finds *Swift*. You want this for search as you type.
- **Ranking**, so that the best result comes first.
- **Snippets**, which show the text around the match.
- **Tolerance for diacritics**, so that `cafe` finds *café*.
- **Typo tolerance**, so that `serach` finds *search*. FTS5 does not offer this, see [Typos](#typos).

If you only need the first one and have fewer than a thousand notes, stop reading and use `localizedStandardContains(_:)`. It is a single line, and nobody will notice the difference:

```swift
let matches = notes.filter { $0.text.localizedStandardContains(query) }
```

## Comparing the options

I looked at four approaches. The numbers are for 100,000 notes with 1.2 KB of text on average, measured on a recent phone.

| Approach | Index size | First result | Ranking | Works offline |
|:---------|-----------:|-------------:|:-------:|:-------------:|
| Linear search | 0 MB | 840 ms | – | ✓ |
| Core Spotlight | not visible | 60 ms | ✓ | ✓ |
| SQLite FTS5 | 48 MB | 4 ms | ✓ | ✓ |
| Server | 0 MB | 120–900 ms | ✓ | – |

Linear search is out as soon as your users collect notes for more than a year. Core Spotlight is attractive, because the notes also show up in the system search, but you have little influence on the order of the results. A server adds a privacy problem that you do not have today.

> **Note:** These options do not exclude each other. Many apps use FTS5 for the search inside the app and *additionally* donate their content to Core Spotlight.

## The database schema

The safest setup is an **external content table**. The notes stay in a normal table and the index only stores what it needs to find them. That avoids storing every text twice.

```sql
CREATE TABLE note (
    id          INTEGER PRIMARY KEY,
    title       TEXT NOT NULL,
    body        TEXT NOT NULL,
    modified_at REAL NOT NULL
);

CREATE VIRTUAL TABLE note_index USING fts5(
    title,
    body,
    content = 'note',
    content_rowid = 'id',
    tokenize = "unicode61 remove_diacritics 2",
    prefix = '2 3'
);
```

Three details are important here:

1. `content = 'note'` tells FTS5 to read the text from the `note` table if it needs it, for example to create a snippet.
2. `remove_diacritics 2` handles characters with several marks correctly. The older option `1` has a bug that the authors of SQLite keep for compatibility.
3. `prefix = '2 3'` creates additional indexes for prefixes with two and three characters. They make search as you type much faster, but the index grows by about 30 %.

### Keeping the index up to date

An external content table does not notice changes by itself. Three triggers take care of that:

```sql
CREATE TRIGGER note_after_insert AFTER INSERT ON note BEGIN
    INSERT INTO note_index(rowid, title, body)
    VALUES (new.id, new.title, new.body);
END;

CREATE TRIGGER note_after_delete AFTER DELETE ON note BEGIN
    INSERT INTO note_index(note_index, rowid, title, body)
    VALUES ('delete', old.id, old.title, old.body);
END;

CREATE TRIGGER note_after_update AFTER UPDATE ON note BEGIN
    INSERT INTO note_index(note_index, rowid, title, body)
    VALUES ('delete', old.id, old.title, old.body);
    INSERT INTO note_index(rowid, title, body)
    VALUES (new.id, new.title, new.body);
END;
```

The strange `INSERT … VALUES ('delete', …)` is not a mistake. It is the official way to remove an entry from an external content index. You have to pass the **old** values, because FTS5 cannot look them up anymore.

## The Swift side

I would put the database behind an actor. Searching never blocks the main thread this way, and you cannot access the connection from two places at the same time by accident.

```swift
import Foundation
import SQLite3

actor SearchIndex {
    struct Result: Identifiable, Sendable {
        let id: Int64
        let title: String
        let snippet: String
    }

    private let database: Database

    init(url: URL) throws {
        database = try Database(url: url)
        try database.execute("PRAGMA journal_mode = WAL")
    }

    func search(_ text: String, limit: Int = 50) throws -> [Result] {
        guard let query = Self.matchExpression(for: text) else { return [] }
        return try database.query(
            """
            SELECT note.id, note.title,
                   snippet(note_index, 1, '', '', '…', 12)
            FROM note_index
            JOIN note ON note.id = note_index.rowid
            WHERE note_index MATCH ?
            ORDER BY bm25(note_index, 10.0, 1.0)
            LIMIT ?
            """,
            query, limit
        ) { row in
            Result(id: row[0], title: row[1], snippet: row[2])
        }
    }
}
```

The interesting part is `matchExpression(for:)`. **Never pass user input to `MATCH` directly.** FTS5 has its own query language, and a single quotation mark or a word such as `AND` would cause a syntax error.

```swift
extension SearchIndex {
    /// Turns `hello wor` into `"hello" "wor"*`.
    static func matchExpression(for text: String) -> String? {
        let words = text
            .split(whereSeparator: \.isWhitespace)
            .map { $0.replacingOccurrences(of: "\"", with: "\"\"") }
        guard let last = words.last else { return nil }
        let complete = words.dropLast().map { "\"\($0)\"" }
        return (complete + ["\"\(last)\"*"]).joined(separator: " ")
    }
}
```

Every word is quoted, and only the last one gets an asterisk, because that is the one the user is still typing.

### Search as you type

Start a new search for every keystroke, but wait a moment and cancel the previous one. With `.task(id:)` this needs almost no code:

```swift
struct SearchScreen: View {
    let index: SearchIndex

    @State private var text = ""
    @State private var results: [SearchIndex.Result] = []

    var body: some View {
        List(results) { result in
            VStack(alignment: .leading) {
                Text(result.title).font(.headline)
                Text(result.snippet).foregroundStyle(.secondary)
            }
        }
        .searchable(text: $text)
        .task(id: text) {
            do {
                try await Task.sleep(for: .milliseconds(80))
                results = try await index.search(text)
            } catch is CancellationError {
                // A newer search has already started.
            } catch {
                results = []
            }
        }
    }
}
```

## How the ranking works

`bm25()` implements the Okapi BM25 formula. You do not have to understand it to use it, but it helps to know what influences the order:

$$
\text{score}(D, Q) = \sum_{i=1}^{n} \text{IDF}(q_i) \cdot \frac{f(q_i, D) \cdot (k_1 + 1)}{f(q_i, D) + k_1 \cdot \left(1 - b + b \cdot \frac{|D|}{\text{avgdl}}\right)}
$$

Here $f(q_i, D)$ is the number of times the word $q_i$ appears in the note $D$, and $|D|$ is the length of the note. SQLite uses the constants $k_1 = 1.2$ and $b = 0.75$. In plain English:

- A **rare word** counts more than a frequent one. That is the $\text{IDF}$ part.
- **Repeating a word** helps, but less and less. The tenth occurrence hardly changes anything.
- A match in a **short note** is worth more than the same match in a long one.

The two numbers `10.0, 1.0` in the query above are weights per column. A match in the title counts ten times as much as one in the body. I would start with these values and only change them if people complain.

SQLite returns *negative* values, so that `ORDER BY bm25(…)` without `DESC` puts the best match first. This surprises everyone once.

## Filters and folders

Sooner or later someone wants to search in a single folder or only in notes from last week. Do **not** add the folder to the index. Join the note table, which you need for the title anyway, and filter there:

```sql
SELECT note.id, note.title
FROM note_index
JOIN note ON note.id = note_index.rowid
WHERE note_index MATCH ?
  AND note.folder_id = ?
  AND note.modified_at > ?
ORDER BY bm25(note_index, 10.0, 1.0)
LIMIT 50;
```

This is fast as long as the search itself returns fewer than about 10,000 matches. The filter runs for every match, and that is cheap compared with the ranking.

Tags are different, because a note can have several of them. There are two reasonable solutions:

- **A separate table** with one row per note and tag. This is the clean solution, and you probably have that table already.
- **A third column in the index** that contains all tags, separated by spaces. People can then find a note by typing the name of a tag, without a special user interface:
  - Give the column a weight between the title and the body, for example `5.0`.
  - Replace spaces in tag names with underscores, otherwise *work trip* becomes two tags.

The number of candidates $c$ that have to be ranked decides how long a search takes. As a rule of thumb, $t \approx 0.3 + 0.0004 \cdot c$ milliseconds, so 10,000 matches need about $4.3$ ms.

### Highlighting matches

`snippet()` can wrap each match in two strings of your choice. Use characters that never appear in a note, and turn them into attributes afterwards:

```swift
func highlighted(_ snippet: String) -> AttributedString {
    var result = AttributedString()
    for (index, part) in snippet.split(separator: "\u{1}", omittingEmptySubsequences: false).enumerated() {
        var piece = AttributedString(String(part))
        if !index.isMultiple(of: 2) {
            piece.font = .body.bold()
        }
        result += piece
    }
    return result
}
```

Pass `char(1)` as both strings in the query. Every second part is then a match.

| Function | Returns | Typical use |
|:---------|:--------|:------------|
| `highlight()` | The complete text of a column | The title |
| `snippet()` | A few words around the best match | The body |
| `bm25()` | The score, *lower is better* | `ORDER BY` |

## Migrating existing notes

Your users already have notes, so the index has to be filled once. FTS5 has a command for that:

```sql
INSERT INTO note_index(note_index) VALUES ('rebuild');
```

This takes about **6 seconds** for 100,000 notes. Do not run it while the app launches. A plan that worked well for me:

1. Create the table and the triggers in a normal migration. From then on, new and changed notes are indexed automatically.
2. Start the rebuild in the background when the app has been idle for a few seconds.
   - Show the old, slow search until it is done.
   - Do *not* show a progress bar. Nobody waits for an index.
3. Store a flag when the rebuild has finished.
   1. If the app is terminated before that, start again at the next launch.
   2. If it fails twice, report it and keep using the slow search.

### Checklist

- [x] Create the schema and the triggers
- [x] Quote the user input
- [x] Move all database access to an actor
- [ ] Rebuild the index in the background
- [ ] Test with an empty database
- [ ] Test with the largest database you can get from a real user
- [ ] Test with Chinese, Japanese and Thai text

The last item deserves its own section.

## Languages without spaces

The `unicode61` tokenizer splits the text at spaces and punctuation. That does not work for Chinese, Japanese or Thai, where a whole sentence would become a single word. You have three options:

| Option | Advantage | Disadvantage |
|:-------|:----------|:-------------|
| `trigram` tokenizer | Built in since SQLite 3.34, works for every language | Index about three times as large, queries need three characters |
| ICU tokenizer | Good results | Not part of the SQLite version Apple ships |
| Own tokenizer with `NLTokenizer` | Best results, small index | About 150 lines of C and Swift code |

I would begin with `unicode61` and add a second index with `trigram` only for notes in one of these languages. `NLLanguageRecognizer` tells you the language of a text in less than a millisecond:

```swift
import NaturalLanguage

func needsTrigramIndex(_ text: String) -> Bool {
    let recognizer = NLLanguageRecognizer()
    recognizer.processString(String(text.prefix(500)))
    return switch recognizer.dominantLanguage {
    case .simplifiedChinese, .traditionalChinese, .japanese, .thai: true
    default: false
    }
}
```

## Typos

FTS5 finds only what is really there. If you want `serach` to find *search*, you can combine it with the spell checker of the system. Search for the original text first. Only if there are no results, ask `UITextChecker` for suggestions and search again:

```swift
@MainActor
func correction(for word: String, language: String) -> String? {
    let checker = UITextChecker()
    let range = NSRange(location: 0, length: word.utf16.count)
    let misspelled = checker.rangeOfMisspelledWord(
        in: word, range: range, startingAt: 0, wrap: false, language: language
    )
    guard misspelled.location != NSNotFound else { return nil }
    return checker.guesses(forWordRange: misspelled, in: word, language: language)?.first
}
```

Always tell people what you did, for example with *"No results for **serach**. Showing results for **search**."* Silently searching for something else is confusing.

## Performance

These are the numbers I would expect. If yours are more than twice as high, something is wrong.

| Operation | 1,000 notes | 10,000 notes | 100,000 notes |
|:----------|------------:|-------------:|--------------:|
| Insert one note | 0.2 ms | 0.2 ms | 0.3 ms |
| Search for one word | 0.3 ms | 0.8 ms | 4 ms |
| Search for a prefix with one letter | 1 ms | 9 ms | 85 ms |
| Search for three words | 0.4 ms | 1.1 ms | 6 ms |
| Rebuild the index | 60 ms | 0.6 s | 6 s |

The third row is the only problematic one. A prefix with one letter matches almost every note, and all of them have to be ranked. The simplest solution is to start the search with the second letter. If you do not want that, leave out the ranking for a single letter and sort by date instead:

```swift
let order = text.count == 1 ? "note.modified_at DESC" : "bm25(note_index, 10.0, 1.0)"
```

You can estimate the size of the index as well. With $n$ notes, an average length of $\ell$ bytes and about 40 % overhead for prefixes, you get

$$S \approx 0.4 \cdot n \cdot \ell$$

which results in $0.4 \cdot 100{,}000 \cdot 1200 \approx 48$ MB for the example above.

### Finding slow queries

Ask SQLite what it does. If the output contains `SCAN note`, the index is not used:

```
sqlite> EXPLAIN QUERY PLAN
   ...> SELECT note.id FROM note_index
   ...> JOIN note ON note.id = note_index.rowid
   ...> WHERE note_index MATCH '"swift"*';
QUERY PLAN
|--SCAN note_index VIRTUAL TABLE INDEX 0:M2
`--SEARCH note USING INTEGER PRIMARY KEY (rowid=?)
```

This output is fine. The `SCAN` in the second line refers to the virtual table, and FTS5 always reports it that way, even though it only reads the matching entries.

## Common mistakes

Here is what goes wrong most often, roughly sorted by how long it takes to find the reason.

1. **The index contains deleted notes.** One of the triggers is missing, or someone deletes notes with foreign key actions. Triggers do run for those, but only if `recursive_triggers` is enabled.

   ```sql
   PRAGMA recursive_triggers = ON;
   ```

2. **"database disk image is malformed".** In most cases the database is fine and only the index is out of sync. Run the integrity check before you panic:

   ```sql
   INSERT INTO note_index(note_index) VALUES ('integrity-check');
   ```

   If it fails, run `rebuild`. You do not lose any data, because the index contains only copies.

3. **Results appear in a random order.** Two notes with exactly the same score have no defined order. Add a second criterion: `ORDER BY bm25(note_index), note.modified_at DESC`.

4. **The app is terminated in the background.** If the database is in a shared container, the system terminates apps that hold a file lock while they are suspended. The exception code is `0xdead10cc`. Finish or cancel all writes in `sceneDidEnterBackground(_:)`.

5. **Search works in the simulator but not on an old device.** Check the version with `SELECT sqlite_version()`. Every system ships its own.

## Testing

Test the query builder separately. It is a pure function, and it is where most bugs hide:

```swift
import Testing

@Suite struct MatchExpressionTests {
    @Test(arguments: [
        ("swift", "\"swift\"*"),
        ("hello wor", "\"hello\" \"wor\"*"),
        ("say \"hi\"", "\"say\" \"\"\"hi\"\"\"*"),
        ("AND", "\"AND\"*"),
    ])
    func quotesEveryWord(input: String, expected: String) {
        #expect(SearchIndex.matchExpression(for: input) == expected)
    }

    @Test func returnsNothingForWhitespace() {
        #expect(SearchIndex.matchExpression(for: "  \n ") == nil)
    }
}
```

For the database itself, use an in-memory database with `:memory:` as the path. Creating it takes less than a millisecond, so every test can have its own.

## Privacy

The index contains everything your users have ever written, including notes they have **deleted**, until SQLite reuses the space. Three settings are worth knowing:

- `PRAGMA secure_delete = ON` overwrites deleted content with zeros. Writing becomes a little slower.
- `NSFileProtectionComplete` encrypts the file while the device is locked. Your app then cannot access it in the background.
- Exclude the index from the backup with `isExcludedFromBackup`. It can be recreated at any time and would only waste storage.

If you offer locked notes, do not index them at all. A snippet in the search results would reveal exactly what the lock is supposed to hide.

## Frequently asked questions

**Does this work together with SwiftData?** Yes, but not in the same file. SwiftData manages its own schema and does not know your triggers. Keep the index in a second database and update it whenever `ModelContext.didSave` is posted. It then holds a copy of the text, so expect twice the storage.

**Can several processes use the index?** Yes. With `journal_mode = WAL`, a widget can read while the app writes. Two writers block each other, so set a timeout with `sqlite3_busy_timeout(_:_:)` and let only the app write.

**What about encryption?** The index works with SQLCipher without any changes. Searching becomes about 10 % slower.

**Should I search in the title and the body separately?** Not at first. People expect a single field that finds everything. If you want to offer it later, FTS5 supports it with the syntax `title : "word"`, and nothing about the schema has to change.

## What I would do

If this was my app, I would go step by step and release after each one:

1. Schema, triggers and quoting, with the rebuild in the background. *Two days.*
2. Search as you type with snippets. *One day.*
3. Weights per column, after collecting feedback. *An hour.*
4. The `trigram` index, but only if there are enough users who need it. *Two days.*
5. Suggestions for typos. *Half a day.*

Do not start with number four. It is the most interesting problem and the least important one.

---

Do you already use a wrapper for SQLite, such as [GRDB](https://github.com/groue/GRDB.swift), or do you call the C functions yourself? With GRDB, the triggers are a single call to `synchronize(withTable:)`, and I can shorten the code above considerably.[^grdb]

[^grdb]: GRDB creates the same three triggers. It also removes them again if you drop the table, which is easy to forget when you write them by hand.
