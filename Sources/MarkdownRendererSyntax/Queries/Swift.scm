; Based on the queries of tree-sitter-swift, Copyright (c) 2021 alex-pinkus, MIT License.
; SyntaxQuery.swift explains the names and conditions.

; Names
(type_identifier) @type
(navigation_expression target: (simple_identifier) @type (#capitalized? @type))
(navigation_suffix (simple_identifier) @property)
(prefix_expression "." (simple_identifier) @property)

; Functions
(function_declaration name: (simple_identifier) @function)
(protocol_function_declaration name: (simple_identifier) @function)
(call_expression (simple_identifier) @function)
(call_expression (navigation_expression (navigation_suffix (simple_identifier) @function)))
(call_expression (prefix_expression (simple_identifier) @function))
((call_expression (simple_identifier) @type) (#capitalized? @type))
(macro_invocation "#" @attribute (simple_identifier) @attribute)

; Attributes and conditions of the compiler
(attribute "@" @attribute)
(attribute (user_type (type_identifier) @attribute))
[(directive) (diagnostic) (shebang_line)] @attribute

; Literals
[(integer_literal) (hex_literal) (oct_literal) (bin_literal) (real_literal)] @number
[(boolean_literal) (nil_literal)] @constant
["true" "false"] @constant
[(line_str_text) (multi_line_str_text) (raw_str_part) (raw_str_end_part) (regex_literal) "\"" "\"\"\""] @string
(str_escaped_char) @escape
(line_string_literal ["\\(" ")"] @escape)
(multi_line_string_literal ["\\(" ")"] @escape)
[(comment) (multiline_comment)] @comment

[
  "as" "as?" "as!" "associatedtype" "async" "await" "break" "case" "class" "continue" "convenience" "deinit" "didSet" "do"
  "distributed" "dynamic" "enum" "extension" "fallthrough" "fileprivate" "for" "func" "get" "guard" "if" "import" "indirect"
  "infix" "init" "inout" "internal" "is" "let" "macro" "mutating" "nonisolated" "nonmutating" "operator" "optional" "override"
  "postfix" "precedencegroup" "prefix" "private" "protocol" "public" "repeat" "required" "return" "self" "some" "any" "static"
  "struct" "subscript" "switch" "try" "typealias" "unowned" "unowned(safe)" "unowned(unsafe)" "var" "weak" "while" "willSet"
  "yield" "_modify"
] @keyword
[
  (as_operator) (catch_keyword) (default_keyword) (else) (function_modifier) (getter_specifier) (inheritance_modifier)
  (member_modifier) (modify_specifier) (mutation_modifier) (parameter_modifier) (property_behavior_modifier)
  (property_modifier) (self_expression) (setter_specifier) (super_expression) (throw_keyword) (throws) (try_operator)
  (visibility_modifier) (where_keyword)
] @keyword
["@escaping" "@autoclosure"] @attribute

; Words that are also allowed as names
(for_statement "in" @keyword)
(lambda_literal "in" @keyword)
(class_declaration declaration_kind: "actor" @keyword)
(unsafe_expression "unsafe" @keyword)
(type_parameter_pack "each" @keyword)
(value_parameter_pack "each" @keyword)
(discard_statement "discard" @keyword)
(consume_expression ["consume" "copy"] @keyword)
(ERROR ["actor" "in"] @keyword)
