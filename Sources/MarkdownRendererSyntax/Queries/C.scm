; Based on the queries of tree-sitter-c, Copyright (c) 2014 Max Brunsfeld, MIT License.
; SyntaxQuery.swift explains the names and conditions.

; Names
((identifier) @constant (#uppercase? @constant))
[(type_identifier) (primitive_type) (sized_type_specifier)] @type
(field_identifier) @property
(statement_identifier) @attribute

; Functions
(call_expression function: (identifier) @function)
(call_expression function: (field_expression field: (field_identifier) @function))
(function_declarator declarator: (identifier) @function)
(preproc_function_def name: (identifier) @function)

; Preprocessor
["#define" "#elif" "#elifdef" "#elifndef" "#else" "#endif" "#if" "#ifdef" "#ifndef" "#include"] @attribute
(preproc_directive) @attribute

; Literals
[(string_literal) (system_lib_string) (char_literal)] @string
(escape_sequence) @escape
(number_literal) @number
[(true) (false) (null)] @constant
(comment) @comment

[
  "break" "case" "const" "constexpr" "continue" "default" "do" "else" "enum" "extern" "for" "goto" "if" "inline" "register"
  "restrict" "return" "sizeof" "static" "struct" "switch" "typedef" "union" "volatile" "while" "_Atomic" "_Generic" "_Noreturn"
] @keyword
