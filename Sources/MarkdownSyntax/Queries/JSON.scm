; Based on the queries of tree-sitter-json, Copyright (c) 2014 Max Brunsfeld, MIT License.
; SyntaxQuery.swift explains the names and conditions.

(string) @string
(pair key: (string) @property)
(escape_sequence) @escape
(number) @number
[(null) (true) (false)] @constant
(comment) @comment
