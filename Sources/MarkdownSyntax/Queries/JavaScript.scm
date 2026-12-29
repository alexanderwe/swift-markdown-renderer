; Based on the queries of tree-sitter-javascript, Copyright (c) 2014 Max Brunsfeld, MIT License.
; SyntaxQuery.swift explains the names and conditions.

; These rules are also used for TypeScript and TSX.

; Names
((identifier) @type (#capitalized? @type))
((identifier) @constant (#uppercase? @constant))
[(property_identifier) (private_property_identifier) (shorthand_property_identifier)] @property

; Functions
(function_declaration name: (identifier) @function)
(function_expression name: (identifier) @function)
(generator_function_declaration name: (identifier) @function)
(method_definition name: [(property_identifier) (private_property_identifier)] @function)
(pair key: (property_identifier) @function value: [(function_expression) (arrow_function)])
(variable_declarator name: (identifier) @function value: [(function_expression) (arrow_function)])
(call_expression function: (identifier) @function)
(call_expression function: (member_expression property: [(property_identifier) (private_property_identifier)] @function))
(new_expression constructor: (identifier) @type)
(decorator "@" @attribute)
(decorator (identifier) @attribute)
(decorator (call_expression function: (identifier) @attribute))

; Literals
(number) @number
[(true) (false) (null) (undefined)] @constant
[(string) (template_string) (regex)] @string
(escape_sequence) @escape
(template_substitution) @plain
(template_substitution ["${" "}"] @escape)
[(comment) (hash_bang_line)] @comment

[(this) (super)] @keyword
[
  "as" "async" "await" "break" "case" "catch" "class" "const" "continue" "debugger" "default" "delete" "do" "else" "export"
  "extends" "finally" "for" "from" "function" "get" "if" "import" "in" "instanceof" "let" "new" "of" "return" "set" "static"
  "switch" "throw" "try" "typeof" "var" "void" "while" "with" "yield"
] @keyword
