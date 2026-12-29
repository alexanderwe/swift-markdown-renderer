; Based on the queries of tree-sitter-java, Copyright (c) 2017 Ayman Nadeem, MIT License.
; SyntaxQuery.swift explains the names and conditions.

; Names
((identifier) @constant (#uppercase? @constant))
[(type_identifier) (boolean_type) (integral_type) (floating_point_type) (void_type)] @type
(interface_declaration name: (identifier) @type)
(class_declaration name: (identifier) @type)
(enum_declaration name: (identifier) @type)
(record_declaration name: (identifier) @type)
(constructor_declaration name: (identifier) @type)
((field_access object: (identifier) @type) (#capitalized? @type))
((scoped_identifier scope: (identifier) @type) (#capitalized? @type))
((method_invocation object: (identifier) @type) (#capitalized? @type))
((method_reference . (identifier) @type) (#capitalized? @type))
(field_access field: (identifier) @property)

; Functions
(method_declaration name: (identifier) @function)
(method_invocation name: (identifier) @function)

; Annotations
(annotation "@" @attribute name: (identifier) @attribute)
(marker_annotation "@" @attribute name: (identifier) @attribute)

; Literals
[
  (hex_integer_literal) (decimal_integer_literal) (octal_integer_literal) (binary_integer_literal)
  (decimal_floating_point_literal) (hex_floating_point_literal)
] @number
[(character_literal) (string_literal)] @string
(escape_sequence) @escape
(string_interpolation) @plain
[(true) (false) (null_literal)] @constant
[(line_comment) (block_comment)] @comment

[
  "abstract" "assert" "break" "case" "catch" "class" "continue" "default" "do" "else" "enum" "exports" "extends" "final"
  "finally" "for" "if" "implements" "import" "instanceof" "interface" "module" "native" "new" "non-sealed" "open" "opens"
  "package" "permits" "private" "protected" "provides" "public" "record" "requires" "return" "sealed" "static" "strictfp"
  "switch" "synchronized" "throw" "throws" "to" "transient" "transitive" "try" "uses" "volatile" "when" "while" "with" "yield"
] @keyword
[(this) (super)] @keyword
