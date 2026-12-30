; Based on the queries of tree-sitter-toml, Copyright (c) Ika, MIT License.
; SyntaxQuery.swift explains the names and conditions.

[(table (bare_key) @type) (table (dotted_key (bare_key) @type))]
[(table_array_element (bare_key) @type) (table_array_element (dotted_key (bare_key) @type))]
[(pair (bare_key) @property) (pair (quoted_key) @property) (pair (dotted_key (bare_key) @property))]
(string) @string
(escape_sequence) @escape
[(integer) (float) (offset_date_time) (local_date_time) (local_date) (local_time)] @number
(boolean) @constant
(comment) @comment
