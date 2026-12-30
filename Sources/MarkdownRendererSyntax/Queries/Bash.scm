; Based on the queries of tree-sitter-bash, Copyright (c) 2017 Max Brunsfeld, MIT License.
; SyntaxQuery.swift explains the names and conditions.

(command_name) @function
(function_definition name: (word) @function)
(variable_name) @property
[(simple_expansion) (expansion)] @property
((command (word) @constant) (#prefix? @constant "-"))

[(string) (raw_string) (ansi_c_string) (heredoc_body) (heredoc_start) (heredoc_end) (regex)] @string
[(command_substitution) (process_substitution)] @plain
[(number) (file_descriptor)] @number
(comment) @comment

[
  "case" "declare" "do" "done" "elif" "else" "esac" "export" "fi" "for" "function" "if" "in" "local" "readonly" "select"
  "then" "typeset" "unset" "unsetenv" "until" "while"
] @keyword
