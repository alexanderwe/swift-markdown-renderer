<!-- Apache-2.0. Changed for this project, see THIRD_PARTY_NOTICES.md. -->

# Auditing the documentation

This guide describes how to check the whole documentation for correctness, gaps,
and style. You take on three roles one after the other: an editor who checks the
existing pages, an engineer who looks for undocumented features, and a writer
who implements the changes.

If you're only asked for a review, stop after phase 2 and report the findings.

## Before you start

Prepare the scope and a place for your findings.

1. Read the standards in [SKILL.md](../SKILL.md) and the conventions in
   [project.md](./project.md).
2. List all pages in scope. `project.md` says where they are and which files to
   leave alone.
3. Create `audit-results-[YYYY-MM-DD].md` in a temporary folder outside the
   repository, so that nobody commits it by accident.

## Phase 1: Check the existing pages

As the editor, read every page in scope from start to finish. A search finds
single words, but not a paragraph that is hard to understand.

### Accuracy

Wrong information does more harm than bad style, so check this first:

- **API:** Every type, method, parameter, and default value exists in the code
  and has the same name and meaning.
- **Code samples:** They match the current API and would compile.
- **Commands and paths:** They exist, and their options are still valid.
- **Numbers:** Limits, sizes, and version numbers match the code.
- **Links:** They lead to an existing page, heading, or symbol.

### Style

Compare each page with the standards. Look for these problems in particular:

- **Voice and tone:** passive voice, past or future tense without a reason, "the
  user" instead of "you" for the reader, stiff or overly casual texts
- **Language:** long-winded sentences, Latin abbreviations, ambiguous dates,
  several terms for the same thing
- **Formatting:** wrong casing in headings, inconsistent lists, wrong use of
  bold, italics, or code font, missing alt text, link text such as "click here"
- **Structure:** missing introductions, skipped heading levels, steps without an
  imperative verb, conditions after the instruction, too many callouts, a table
  of contents

### Record your findings

Add each finding to the results file with these details:

- the file and line
- the problem, for example "Accuracy: the default of `maximumByteCount` is 20 MB,
  not 10 MB"
- a specific recommendation, for example "Replace '10 MB' with '20 MB'"
- the severity: **wrong**, **missing**, or **style**

## Phase 2: Look for undocumented features

As the engineer, compare the code with the documentation.

1. **Go through the public API:** Look for public symbols without a
   documentation comment, and for features that no guide mentions.
2. **Go through recent changes:** Read the commits since the last release, or
   the changelog if there is one. Check whether new and changed behavior is
   documented.
3. **Decide what is worth documenting:** Not every symbol needs a guide, but a
   reader has to be able to discover every major feature.
4. **Record your findings:** Describe the feature and suggest where to document
   it.

## Phase 3: Implement the changes

As the writer, decide what to change. Start with what is wrong, continue with
what is missing, and finish with the style.

1. **Decide:** Accept, adjust, or reject each finding. Note the reason in the
   results file, so that a person can follow your decisions later.
2. **Edit:** Follow phase 3 in [SKILL.md](../SKILL.md). Be careful if you replace
   the same words in many places:
   - Don't change code blocks, inline code, commands, or file paths.
   - Don't change quoted error messages, labels, or log output. If a rule says to
     avoid "please," it still stays in `Error: Please contact your administrator`.
   - Check that a sentence still starts with a capital letter after you've
     removed its first word.
3. **Regenerate:** If a page is generated from the code, change its source and
   run the generator instead of editing the page.
4. **Verify:** Follow phase 4 in [SKILL.md](../SKILL.md).
5. **Report:** Summarize what you changed, what you rejected and why, and what
   needs a decision by someone else.
