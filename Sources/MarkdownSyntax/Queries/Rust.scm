; Based on the queries of tree-sitter-rust, Copyright (c) 2017 Maxim Sokolov, MIT License.
; SyntaxQuery.swift explains the names and conditions.

; Names
((identifier) @type (#capitalized? @type))
((identifier) @constant (#uppercase? @constant))
[(type_identifier) (primitive_type)] @type
[(field_identifier) (shorthand_field_identifier)] @property
(lifetime) @attribute

; Functions
(call_expression function: (identifier) @function)
(call_expression function: (field_expression field: (field_identifier) @function))
(call_expression function: (scoped_identifier name: (identifier) @function))
(generic_function function: (identifier) @function)
(generic_function function: (scoped_identifier name: (identifier) @function))
(generic_function function: (field_expression field: (field_identifier) @function))
(function_item name: (identifier) @function)
(function_signature_item name: (identifier) @function)
(macro_invocation macro: (identifier) @function "!" @function)
(macro_definition name: (identifier) @function)
((call_expression function: (identifier) @type) (#capitalized? @type))
((call_expression function: (scoped_identifier name: (identifier) @type)) (#capitalized? @type))

[(attribute_item) (inner_attribute_item)] @attribute

; Literals
[(char_literal) (string_literal) (raw_string_literal)] @string
(escape_sequence) @escape
[(integer_literal) (float_literal)] @number
(boolean_literal) @constant
[(line_comment) (block_comment)] @comment

[
  "as" "async" "await" "break" "const" "continue" "default" "dyn" "else" "enum" "extern" "fn" "for" "gen" "if" "impl" "in"
  "let" "loop" "macro_rules!" "match" "mod" "move" "pub" "raw" "ref" "return" "static" "struct" "trait" "type" "union"
  "unsafe" "use" "where" "while" "yield"
] @keyword
[(crate) (mutable_specifier) (self) (super)] @keyword
