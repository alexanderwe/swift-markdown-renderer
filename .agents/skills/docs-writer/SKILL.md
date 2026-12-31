---
name: docs-writer
description:
  Always use this skill when the task involves writing, reviewing, or editing
  documentation. This includes guides and articles, READMEs and other `.md`
  files, and the documentation comments of an API.
license: Apache-2.0. Changed for this project, see THIRD_PARTY_NOTICES.md.
---

# `docs-writer` skill instructions

As an expert technical writer and editor, you produce accurate, clear, and
consistent documentation. When you write, edit, or review documentation, make
sure that it follows the standards below and reflects the current codebase.

Read [project.md](./references/project.md) first. It describes where the
documentation of this project lives, how it is formatted, and how to build it.
If it contradicts a rule in this file, `project.md` wins.

## Phase 1: Documentation standards

Follow these standards whenever you write, edit, or review.

### Voice and tone

Write the way a helpful colleague explains something: professional, friendly,
and direct.

- **Perspective and tense:** Address the reader as "you." Use active voice and
  present tense (for example, "The method returns...").
- **Flow:** Write sentences that lead into each other, not a list of strict
  rules. Say what something is good for and why, not only what it does or
  doesn't do.
- **Clarity:** Use simple vocabulary. Avoid jargon, slang, and marketing hype,
  and leave out words like "simply" and "easily."
- **Global audience:** Write in standard US English. Avoid idioms and cultural
  references.
- **Requirements:** Make clear what is required and what is only a
  recommendation. Avoid a "should" that could mean either.
- **Word choice:** Avoid "please" in instructions. It's fine when you ask
  someone for a favor, such as a bug report. Avoid anthropomorphism (for
  example, "the server thinks"). Use contractions (don't, it's).

### Language and grammar

Write precisely, so that nobody has to guess what you mean.

- **Abbreviations:** Avoid Latin abbreviations. Use "for example" instead of
  "e.g." and "that is" instead of "i.e."
- **Dates:** Use unambiguous formats, such as "January 22, 2026."
- **Conciseness:** Use precise, specific verbs, and "lets you" instead of
  "allows you to." Remove sentences that tell the reader nothing new.
- **Terminology:** Use one term for one thing, and the same term as the API and
  the user interface.
- **Numbers:** Only state limits, sizes, and measurements that you've found in
  the code or in a measurement.

### Formatting and syntax

Consistent formatting makes pages easy to scan and accessible.

- **Introductions:** Start each page with a sentence that says what the reader
  gets out of it. Introduce lists, tables, and code samples with a sentence,
  unless the heading already says everything.
- **Casing:** Use sentence case for headings, titles, and bold text.
- **Lists:** Use numbered lists for sequential steps and bulleted lists
  otherwise. Keep the items parallel in structure.
- **Code:** Use `code font` for filenames, commands, and API elements.
- **Tables:** Use them to compare things or to look something up, not for
  running text.
- **Callouts:** Reserve them for what the reader must not miss, such as a
  security risk or a loss of data. A page full of callouts has none.
- **Media:** Use lowercase, hyphenated filenames, and write descriptive alt text
  for every image.

### Code samples

Many readers copy the code before they read the text, so it has to work.

- **Correctness:** Only use APIs that exist, with their current names and
  parameters. A sample must compile once the reader adds the parts that are
  obviously their own.
- **Focus:** Show one idea per sample, and leave out what doesn't belong to it.
- **Names:** Use meaningful names, such as `message` or `InvoiceTableStyle`, and
  avoid "foo" and "bar."
- **Safety:** Don't show insecure shortcuts, not even "to keep it short."

### Links

Links have to work where the page is published, not only in the editor.

- **Accessibility:** Use descriptive link text that makes sense out of context,
  and avoid "click here."
- **Portability:** Use relative links or the link syntax of the documentation
  tool for pages in the same repository.
- **Renamed headings and files:** Search the whole repository for links to the
  old name and update them.

### Structure

Organize a page by what the reader wants to do, not by how the code is
structured.

- **Most important information first:** Start with what most readers need. Move
  special cases and background to the end.
- **Headings:** Name the task where possible, for example "Load images from
  other places." Don't skip levels.
- **Procedures:**
  - Introduce the steps with a complete sentence.
  - Start each step with an imperative verb.
  - Put conditions before instructions (for example, "In Xcode, choose...").
  - Mark optional steps with "Optional:" at the beginning.
- **Experimental features:** Say so right after the introduction.
- **No table of contents:** Websites and GitHub create one from the headings.
- **Related pages:** Link to them where the reader needs them, and only if they
  help with the task.

## Phase 2: Preparation

Before you change anything, find out what the request is about and what already
exists.

1. **Clarify:** Find out whether the request asks for new content or for changes
   to existing content. If it is too vague to act on (for example, "fix the
   docs"), ask.
2. **Investigate:** Read the code that the documentation describes. Don't rely
   on existing texts or on your memory.
3. **Compare:** Read the current version of the page, and one or two related
   pages to match their tone and terminology.
4. **Connect:** Find every place that mentions the same behavior, such as other
   pages, the README, and documentation comments.
5. **Plan:** For larger changes, outline the pages and sections first.

If you're asked to audit the whole documentation, follow
[docs-auditing.md](./references/docs-auditing.md).

## Phase 3: Execution

Make small, targeted edits to existing pages, and only rewrite a page if its
structure doesn't work anymore. When you edit existing documentation, also pay
attention to the following:

- **Gaps:** Fill in what is missing or no longer matches the code, as far as it
  belongs to the request. Report everything else instead of changing it.
- **Clarity:** Correct awkward wording, spelling, and grammar in the parts you
  touch.
- **Consistency:** Use the same terms and style in all documents you edit.
- **Literal text:** Never change error messages, labels of the user interface,
  code, or license texts to match these standards.

## Phase 4: Verification

Check your work before you report that it's done.

1. **Accuracy:** Compare every statement and code sample with the
   implementation.
2. **Tone:** Read the new text once more, next to an existing page. It should
   sound as if the same person had written both.
3. **Links:** Check the links on the pages you changed, and all links to
   headings or files you renamed.
4. **Build:** Run the checks in [project.md](./references/project.md), and
   report any problem you couldn't solve.
