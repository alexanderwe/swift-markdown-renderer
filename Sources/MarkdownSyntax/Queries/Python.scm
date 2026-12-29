; Based on the queries of tree-sitter-python, Copyright (c) 2016 Max Brunsfeld, MIT License.
; SyntaxQuery.swift explains the names and conditions.

; Names
((identifier) @type (#capitalized? @type))
((identifier) @constant (#uppercase? @constant))
(attribute attribute: (identifier) @property)
(keyword_argument name: (identifier) @property)
(type (identifier) @type)
(type (subscript (identifier) @type))
(type (generic_type (identifier) @type))
(class_definition name: (identifier) @type)

; Functions
(call function: (identifier) @function)
(call function: (attribute attribute: (identifier) @function))
(function_definition name: (identifier) @function)
((call function: (identifier) @type)
  (#any-of? @type "bool" "bytearray" "bytes" "complex" "dict" "float" "frozenset" "int" "list" "object" "set" "str" "tuple"))
((call function: (identifier) @type) (#capitalized? @type))

; Decorators
(decorator "@" @attribute)
(decorator (identifier) @attribute)
(decorator (attribute (identifier) @attribute))
(decorator (call function: (identifier) @attribute))
(decorator (call function: (attribute (identifier) @attribute)))

; Literals
[(integer) (float)] @number
[(none) (true) (false) (ellipsis)] @constant
(string) @string
(escape_sequence) @escape
(interpolation) @plain
(comment) @comment

[
  "and" "as" "assert" "async" "await" "break" "case" "class" "continue" "def" "del" "elif" "else" "except" "exec" "finally"
  "for" "from" "global" "if" "import" "in" "is" "lambda" "match" "nonlocal" "not" "or" "pass" "print" "raise" "return" "try"
  "type" "while" "with" "yield" "is not" "not in"
] @keyword
((identifier) @keyword (#any-of? @keyword "self" "cls"))
