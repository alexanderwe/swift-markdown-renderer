#pragma clang diagnostic ignored "-Weverything"
#include "scanner.h"

void *markdown_tree_sitter_typescript_external_scanner_create() { return NULL; }

void markdown_tree_sitter_typescript_external_scanner_destroy(void *payload) {}

unsigned markdown_tree_sitter_typescript_external_scanner_serialize(void *payload, char *buffer) { return 0; }

void markdown_tree_sitter_typescript_external_scanner_deserialize(void *payload, const char *buffer, unsigned length) {}

bool markdown_tree_sitter_typescript_external_scanner_scan(void *payload, TSLexer *lexer, const bool *valid_symbols) {
    return external_scanner_scan(payload, lexer, valid_symbols);
}
