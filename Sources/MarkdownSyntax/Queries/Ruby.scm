; Based on the queries of tree-sitter-ruby, Copyright (c) 2016 Rob Rix, MIT License.
; SyntaxQuery.swift explains the names and conditions.

; Names
(constant) @type
((constant) @constant (#uppercase? @constant))
[(class_variable) (instance_variable) (global_variable)] @property
[(simple_symbol) (delimited_symbol) (bare_symbol)] @constant
(hash_key_symbol) @property
(keyword_parameter name: (identifier) @property)

; Functions
(call method: (identifier) @function)
(method name: [(identifier) (constant)] @function)
(singleton_method name: [(identifier) (constant)] @function)
(alias (identifier) @function)
(setter (identifier) @function)

; Literals
[(string) (bare_string) (subshell) (heredoc_body) (heredoc_beginning) (regex) (character)] @string
(escape_sequence) @escape
(interpolation) @plain
(interpolation ["#{" "}"] @escape)
[(integer) (float) (rational) (complex)] @number
[(nil) (true) (false) (file) (line) (encoding)] @constant
(comment) @comment

[
  "alias" "and" "begin" "break" "case" "class" "def" "defined?" "do" "else" "elsif" "end" "ensure" "for" "if" "in" "module"
  "next" "not" "or" "redo" "rescue" "retry" "return" "then" "undef" "unless" "until" "when" "while" "yield"
] @keyword
[(self) (super)] @keyword
((identifier) @keyword
  (#any-of? @keyword
    "attr_accessor" "attr_reader" "attr_writer" "extend" "include" "private" "protected" "public" "raise" "require"
    "require_relative"))
