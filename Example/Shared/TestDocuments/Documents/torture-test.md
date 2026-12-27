Setext heading, level 1
=======================

Setext heading, level 2
-----------------------

# ATX heading with closing marks #
###### Level 6
####### Seven marks are a paragraph
#No space, no heading

## Emphasis

*emphasis* _emphasis_ **strong** __strong__ ***both*** ___both___ ~~deleted~~

**strong with *emphasis* inside** and *emphasis with **strong** inside*

snake_case_word, 2*3*4, \*escaped\*, ** not strong **, *unclosed

**Strong across
two lines** and a hard break with two spaces  
or with a backslash\
at the end of the line.

## Code spans

`simple` ``with ` backtick`` ` leading and trailing ` `a  b` `**not strong**` `unclosed

## Links

[inline](https://example.com) [with title](https://example.com "Title") [empty]() [relative](page.md) [fragment](#links)

[reference][ref] [ref][] [ref] [Case Insensitive][REF] [missing][nowhere]

<https://example.com/autolink> <hello@example.com> www.example.com https://example.com/path?a=1&b=2. (https://example.com/a_(b))

[**strong** *emphasis* `code`](https://example.com) [brackets [inside]](https://example.com) [spaces](<https://example.com/a b>)

[javascript](javascript:alert(1)) [data](data:text/html,hello)

[ref]: https://example.com/reference 'Reference title'

## Images

![Alternative text](https://example.com/image.png) ![](https://example.com/no-description.png "Only a title")

[![Linked image](https://example.com/badge.svg)](https://example.com)

## Lists

- a
- b


- c after two blank lines

* different marker, new list
+ and another one

3. starts at three
4. four
9. the number is ignored

10) with a parenthesis
11) eleven

- item

  second paragraph of the item

      code in the item

  > quote in the item

- - - three lists in one line

1. one
   - two
     1. three
        - four
          1. five
             - six

-
- the item before is empty

- [ ] open
- [x] done
- [X] also done
- [ ]no space
- not a task

## Quotes

> first line
continuation without a mark
> > nested
> > > three levels
>
> - list
>   1. nested list
>
> ```
> code
> ```

## Blocks

***
---
___
 * * *

    indented code

```
unclosed inline **strong** in a fence
```

Paragraph directly followed by a fence
```
code
```
and directly followed by text.

| a | b |
|---|:-:|
| 1 | 2 |
text directly below becomes a row

|not|a table|
|---|

## HTML

<div class="note">
  <strong>Raw</strong> HTML
</div>

Inline <kbd>HTML</kbd>, a <br> break and a <!-- comment -->.

<script>alert("This must never run.")</script>

## Entities and escapes

&amp; &lt; &gt; &copy; &nbsp;| &#8364; &#x1F600; &unknown; &#0;

\! \" \# \$ \% \& \' \( \) \* \+ \, \- \. \/ \: \; \< \= \> \? \@ \[ \\ \] \^ \_ \` \{ \| \} \~ \a

## Footnotes

First[^1], named[^note], first again[^1] and missing[^missing].

[^1]: A short note.
[^note]: A note with several blocks.

    The second paragraph.

    - A list

## Math

Inline $a^2 + b^2 = c^2$ and \(e^{i\pi} + 1 = 0\), but not $5 and $10 or \$x\$.

$$
\int_0^\infty e^{-x^2} \, dx = \frac{\sqrt{\pi}}{2}
$$

\[
\begin{pmatrix} a & b \\ c & d \end{pmatrix}
\]

Invalid: $\frac{1}{$ and $$\undefined{x}$$

## Whitespace

	A tab starts code.

A line with trailing spaces   
Multiple     spaces     inside.

Zero​width​space, non breaking space and soft­hyphen.

## Long words

aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa

## The end

**Unclosed strong at the very end of the document
