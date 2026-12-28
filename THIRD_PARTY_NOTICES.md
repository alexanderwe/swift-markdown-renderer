# Third-Party Notices

Apps with MarkdownRenderer also contain code from the projects below. Their licenses ask for these notices in the app, for example on a page with acknowledgements. You can copy them from here, together with the [license of MarkdownRenderer](LICENSE.md).

| Project | License | Part of your app |
|---|---|---|
| [swift-cmark](https://github.com/swiftlang/swift-cmark) | BSD-2-Clause, some files MIT | Always |
| [SwiftMath](https://github.com/mgriebling/SwiftMath) | MIT | Only with the trait `Math` |
| Fonts in SwiftMath | OFL-1.1, GUST Font License | Only with the trait `Math` |
| [GitHub Flavored Markdown specification](https://github.github.com/gfm/) | CC-BY-SA-4.0 | Never, only in the tests |
| Agent skills by Antoine van der Lee | MIT | Never, only in the repository |

The notices belong to swift-cmark 0.9.0 and SwiftMath 1.8.1, the exact versions in [Package.swift](Package.swift).

## swift-cmark

```text
Copyright (c) 2014, John MacFarlane

All rights reserved.

Redistribution and use in source and binary forms, with or without
modification, are permitted provided that the following conditions are met:

    * Redistributions of source code must retain the above copyright
      notice, this list of conditions and the following disclaimer.

    * Redistributions in binary form must reproduce the above
      copyright notice, this list of conditions and the following
      disclaimer in the documentation and/or other materials provided
      with the distribution.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS
"AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT
LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR
A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT
OWNER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL,
SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT
LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE,
DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY
THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
(INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE
OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
```

These files of swift-cmark have the MIT license:

- `houdini.h`, `houdini_href_e.c`, `houdini_html_e.c` and `houdini_html_u.c` derive from <https://github.com/vmg/houdini>.
- `buffer.h`, `buffer.c` and `chunk.h` derive from code of GitHub.
- `utf8.c` derives from [utf8proc](http://www.public-software-group.org/utf8proc).

```text
Copyright (C) 2012 Vicent Martí
Copyright (C) 2012 Github, Inc.
Copyright (C) 2009 Public Software Group e. V., Berlin, Germany

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## SwiftMath

SwiftMath is a translation of [iosMath](https://github.com/kostub/iosMath) to Swift.

```text
MIT License

Copyright (c) 2023 Computer Inspirations
Copyright (c) 2013 MathChat

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

### Fonts

The app contains the fonts in `mathFonts.bundle`, together with the texts of both licenses (`OFL.txt` and `GUST-FONT-LICENSE.txt`). Every font also names its authors and its license in its own metadata.

| License | Fonts |
|---|---|
| [SIL Open Font License 1.1](https://openfontlicense.org) | Asana Math, Euler Math, Fira Math, Garamond Math, KpMath Light, KpMath Sans, Lete Sans Math, Libertinus Math, Noto Sans Math, XITS Math |
| [GUST Font License](http://tug.org/fonts/licenses/GUST-FONT-LICENSE.txt) | Latin Modern Math, TeX Gyre Termes Math |

## GitHub Flavored Markdown specification

[`SpecificationExamples.swift`](Tests/MarkdownCoreTests/Documents/SpecificationExamples.swift) contains the examples of the specification, version 0.29. It is based on the CommonMark specification, Copyright (C) 2014-15 John MacFarlane, and has the license [CC-BY-SA-4.0](LICENSES/CC-BY-SA-4.0.txt). The file only contains the Markdown sources, without the explanations and the HTML.

Only the tests use it. It is not a part of the library.

## Agent skills

The folder `.agents/skills` contains instructions for coding agents that work on this repository: [Swift Concurrency](https://github.com/AvdLee/Swift-Concurrency-Agent-Skill), [Swift Testing](https://github.com/AvdLee/Swift-Testing-Agent-Skill) and [SwiftUI](https://github.com/AvdLee/SwiftUI-Agent-Skill). `skills-lock.json` contains their versions. They are not a part of the library.

```text
MIT License

Copyright (c) 2026 Antoine van der Lee

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```
