; Based on the queries of tree-sitter-typescript, Copyright (c) 2017 Max Brunsfeld, MIT License.
; SyntaxQuery.swift explains the names and conditions.

; These rules are added to the ones of JavaScript, and also used for TSX.

[(type_identifier) (predefined_type)] @type
(function_signature name: (identifier) @function)
(method_signature name: (property_identifier) @function)
(abstract_method_signature name: (property_identifier) @function)

(template_literal_type) @string
(template_type) @plain

[
  "abstract" "declare" "enum" "implements" "infer" "interface" "is" "keyof" "namespace" "override" "private" "protected"
  "public" "readonly" "satisfies" "type"
] @keyword
