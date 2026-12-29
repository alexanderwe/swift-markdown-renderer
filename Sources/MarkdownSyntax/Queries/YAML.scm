; Based on the queries of tree-sitter-yaml, Copyright (c) 2024 tree-sitter-grammars contributors, 2019-2021 Ika, MIT License.
; SyntaxQuery.swift explains the names and conditions.

[(double_quote_scalar) (single_quote_scalar) (block_scalar) (string_scalar)] @string
(escape_sequence) @escape
[(integer_scalar) (float_scalar) (timestamp_scalar)] @number
[(boolean_scalar) (null_scalar)] @constant

(block_mapping_pair key: (flow_node [(double_quote_scalar) (single_quote_scalar)] @property))
(block_mapping_pair key: (flow_node (plain_scalar (_) @property)))
(flow_mapping (_ key: (flow_node [(double_quote_scalar) (single_quote_scalar)] @property)))
(flow_mapping (_ key: (flow_node (plain_scalar (_) @property))))

(tag) @type
[(anchor) (alias)] @attribute
[(yaml_directive) (tag_directive) (reserved_directive)] @attribute
(comment) @comment
