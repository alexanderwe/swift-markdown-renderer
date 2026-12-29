; Based on the queries of tree-sitter-diff, Copyright (c) 2021 Michael Davis, MIT License.
; SyntaxQuery.swift explains the names and conditions.

[(addition) (new_file)] @inserted
[(deletion) (old_file)] @deleted
(binary_hunk) @plain
[(command) (index) (similarity) (dissimilarity) (file_change) (binary_change)] @keyword
(location) @attribute
(commit) @constant
(comment) @comment
