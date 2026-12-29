; Based on the queries of tree-sitter-javascript, Copyright (c) 2014 Max Brunsfeld, MIT License.
; SyntaxQuery.swift explains the names and conditions.

; These rules are added to the ones of JavaScript and TSX.

(jsx_opening_element name: (identifier) @tag)
(jsx_closing_element name: (identifier) @tag)
(jsx_self_closing_element name: (identifier) @tag)
((jsx_opening_element name: (identifier) @type) (#capitalized? @type))
((jsx_closing_element name: (identifier) @type) (#capitalized? @type))
((jsx_self_closing_element name: (identifier) @type) (#capitalized? @type))
(jsx_attribute (property_identifier) @attribute)
(html_character_reference) @escape
