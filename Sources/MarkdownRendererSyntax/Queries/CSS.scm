; Based on the queries of tree-sitter-css, Copyright (c) 2018 Max Brunsfeld, MIT License.
; SyntaxQuery.swift explains the names and conditions.

; Selectors
[(tag_name) (nesting_selector) (universal_selector)] @tag
[(class_name) (id_name) (namespace_name)] @type
(attribute_name) @attribute
(pseudo_element_selector (tag_name) @attribute)
(pseudo_class_selector (class_name) @attribute)

[(property_name) (feature_name)] @property
(function_name) @function

[(string_value) (attribute_selector (plain_value))] @string
[(color_value) (integer_value) (float_value)] @number
[(comment) (js_comment)] @comment

["@charset" "@import" "@keyframes" "@media" "@namespace" "@supports" "and" "not" "only" "or"] @keyword
[(at_keyword) (from) (to) (important)] @keyword
