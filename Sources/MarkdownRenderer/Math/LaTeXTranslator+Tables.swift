#if Math && (os(iOS) || os(macOS) || os(visionOS))
extension LaTeXTranslator {
    // MARK: - Public Properties
    /// Characters that SwiftMath does not accept after commands such as `\left`, and the space that is not broken.
    static let characters: [Character: String] = [
        "~": #"\ "#, "⟨": #"\langle "#, "⟩": #"\rangle "#, "‖": #"\Vert "#,
        "⌊": #"\lfloor "#, "⌋": #"\rfloor "#, "⌈": #"\lceil "#, "⌉": #"\rceil "#,
    ]

    /// What to write instead of a command.
    static let commands: [String: String] = {
        var commands = [
            // Nothing in a formula depends on these.
            "nonumber": "", "notag": "", "hline": "", "strut": "", "mathstrut": "", "smash": "", "ensuremath": "",
            // Other names
            "pmb": #"\boldsymbol"#, "bold": #"\mathbf"#, "mathbbm": #"\mathbb"#, "mathds": #"\mathbb"#, "Bbb": #"\mathbb"#,
            "it": #"\mit"#, "hdots": #"\ldots"#, "dotsc": #"\ldots"#, "dotso": #"\ldots"#, "dotsb": #"\cdots"#,
            "dotsm": #"\cdots"#, "dotsi": #"\cdots"#, "middot": #"\cdot"#, "overparen": #"\overgroup"#,
            "overarc": #"\overgroup"#, "wideparen": #"\overgroup"#,
            // Both sides are as high as their content, and so is the bracket between them.
            "middle": #"\right.\left"#,
            "argmax": #"\operatorname*{arg\ max}"#, "argmin": #"\operatorname*{arg\ min}"#,
            "varlimsup": #"\limsup"#, "varliminf": #"\liminf"#,
        ]
        for name in ["Tr", "tr", "rank", "diag", "sgn", "sign", "erf", "softmax", "Var", "Cov"] {
            commands[name] = #"\operatorname{\#(name)}"#
        }
        // The fonts have these symbols, only the commands are missing.
        for (kind, symbols) in symbols {
            for (name, symbol) in symbols { commands[name] = #"\\#(kind){\#(symbol)}"# }
        }
        return commands
    }()

    /// Operators that are larger in display formulas.
    static let operators: [String: Character] = [
        "sum": "∑", "prod": "∏", "coprod": "∐", "int": "∫", "iint": "∬", "iiint": "∭", "oint": "∮", "bigcup": "⋃",
        "bigcap": "⋂", "bigsqcup": "⨆", "bigvee": "⋁", "bigwedge": "⋀", "bigoplus": "⨁", "bigotimes": "⨂",
    ]

    /// Commands that put brackets around their argument.
    static let brackets: [String: (left: String, right: String)] = [
        "abs": ("|", "|"), "norm": (#"\|"#, #"\|"#), "set": (#"\{"#, #"\}"#), "Set": (#"\{"#, #"\}"#),
    ]

    // MARK: - Private Properties
    private static let symbols: [String: [String: Character]] = [
        "mathrel": [
            "leadsto": "⇝", "rightsquigarrow": "⇝", "rightharpoonup": "⇀", "rightharpoondown": "⇁", "leftharpoonup": "↼",
            "leftharpoondown": "↽", "leftrightharpoons": "⇋", "rightleftarrows": "⇄", "rightrightarrows": "⇉",
            "curvearrowleft": "↶", "curvearrowright": "↷", "circlearrowleft": "↺", "circlearrowright": "↻", "multimap": "⊸",
            "upharpoonright": "↾", "nrightarrow": "↛", "nleftarrow": "↚", "nRightarrow": "⇏", "nLeftarrow": "⇍", "triangleq": "≜",
            "coloneqq": "≔", "eqqcolon": "≕", "vcentcolon": "∶", "vDash": "⊨", "Vdash": "⊩", "Vvdash": "⊪", "Join": "⋈",
            "lessgtr": "≶", "gtrless": "≷", "lesssim": "≲", "gtrsim": "≳", "lessapprox": "⪅", "gtrapprox": "⪆",
            "leqq": "≦", "geqq": "≧", "approxeq": "≊", "backsim": "∽", "eqsim": "≂", "trianglelefteq": "⊴",
            "trianglerighteq": "⊵", "vartriangleleft": "⊲", "vartriangleright": "⊳", "frown": "⌢", "smile": "⌣",
            "subseteqq": "⫅", "supseteqq": "⫆", "preccurlyeq": "≼", "succcurlyeq": "≽",
        ],
        "mathbin": ["triangleleft": "◁", "triangleright": "▷", "bigtriangleup": "△", "bigtriangledown": "▽"],
        "mathord": [
            "Diamond": "◇", "lozenge": "◊", "blacklozenge": "⧫", "blacktriangle": "▲", "triangledown": "▽", "bigstar": "★",
            "diamondsuit": "♢", "heartsuit": "♡", "clubsuit": "♣", "spadesuit": "♠", "flat": "♭", "natural": "♮",
            "sharp": "♯", "eth": "ð", "Finv": "Ⅎ", "Game": "⅁", "backprime": "‵", "digamma": "ϝ", "qed": "□", "square": "□",
        ],
        "mathopen": ["llbracket": "⟦", "ulcorner": "⌜", "llcorner": "⌞"],
        "mathclose": ["rrbracket": "⟧", "urcorner": "⌝", "lrcorner": "⌟"],
    ]
}
#endif
