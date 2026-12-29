; Based on the queries of tree-sitter-go, Copyright (c) 2014 Max Brunsfeld, MIT License.
; SyntaxQuery.swift explains the names and conditions.

; Names
(type_identifier) @type
(field_identifier) @property
(literal_element (identifier) @property)

; Functions
(call_expression function: (identifier) @function)
(call_expression function: (selector_expression field: (field_identifier) @function))
(function_declaration name: (identifier) @function)
(method_declaration name: (field_identifier) @function)
(method_elem name: (field_identifier) @function)

; Literals
[(interpreted_string_literal) (raw_string_literal) (rune_literal)] @string
(escape_sequence) @escape
[(int_literal) (float_literal) (imaginary_literal)] @number
[(true) (false) (nil) (iota)] @constant
(comment) @comment

[
  "break" "case" "chan" "const" "continue" "default" "defer" "else" "fallthrough" "for" "func" "go" "goto" "if" "import"
  "interface" "map" "package" "range" "return" "select" "struct" "switch" "type" "var"
] @keyword
