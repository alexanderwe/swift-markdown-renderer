; Based on the queries of tree-sitter-html, Copyright (c) 2014 Max Brunsfeld, MIT License.
; SyntaxQuery.swift explains the names and conditions.

[(tag_name) (erroneous_end_tag_name)] @tag
(attribute_name) @attribute
[(attribute_value) (quoted_attribute_value)] @string
(entity) @escape
(doctype) @keyword
(comment) @comment

(script_element (raw_text) @embedded.JavaScript)
(style_element (raw_text) @embedded.CSS)
