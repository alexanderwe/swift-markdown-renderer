// Created by Scripts/update-parsers.py
#ifndef MARKDOWN_RENDERER_TREE_SITTER_H
#define MARKDOWN_RENDERER_TREE_SITTER_H

#include "tree_sitter/api.h"

const TSLanguage *markdown_tree_sitter_bash(void);
const TSLanguage *markdown_tree_sitter_c(void);
const TSLanguage *markdown_tree_sitter_css(void);
const TSLanguage *markdown_tree_sitter_diff(void);
const TSLanguage *markdown_tree_sitter_go(void);
const TSLanguage *markdown_tree_sitter_html(void);
const TSLanguage *markdown_tree_sitter_java(void);
const TSLanguage *markdown_tree_sitter_javascript(void);
const TSLanguage *markdown_tree_sitter_json(void);
const TSLanguage *markdown_tree_sitter_python(void);
const TSLanguage *markdown_tree_sitter_ruby(void);
const TSLanguage *markdown_tree_sitter_rust(void);
const TSLanguage *markdown_tree_sitter_swift(void);
const TSLanguage *markdown_tree_sitter_toml(void);
const TSLanguage *markdown_tree_sitter_tsx(void);
const TSLanguage *markdown_tree_sitter_typescript(void);
const TSLanguage *markdown_tree_sitter_yaml(void);

#endif
