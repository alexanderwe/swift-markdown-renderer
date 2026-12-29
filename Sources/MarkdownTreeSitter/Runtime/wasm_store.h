#ifndef TREE_SITTER_WASM_H_
#define TREE_SITTER_WASM_H_

#ifdef __cplusplus
extern "C" {
#endif

#include "tree_sitter/api.h"
#include "./parser.h"

bool markdown_ts_wasm_store_start(TSWasmStore *self, TSLexer *lexer, const TSLanguage *language);
void markdown_ts_wasm_store_reset(TSWasmStore *self);
bool markdown_ts_wasm_store_has_error(const TSWasmStore *self);

bool markdown_ts_wasm_store_call_lex_main(TSWasmStore *self, TSStateId state);
bool markdown_ts_wasm_store_call_lex_keyword(TSWasmStore *self, TSStateId state);

uint32_t markdown_ts_wasm_store_call_scanner_create(TSWasmStore *self);
void markdown_ts_wasm_store_call_scanner_destroy(TSWasmStore *self, uint32_t scanner_address);
bool markdown_ts_wasm_store_call_scanner_scan(TSWasmStore *self, uint32_t scanner_address, uint32_t valid_tokens_ix);
uint32_t markdown_ts_wasm_store_call_scanner_serialize(TSWasmStore *self, uint32_t scanner_address, char *buffer);
void markdown_ts_wasm_store_call_scanner_deserialize(TSWasmStore *self, uint32_t scanner, const char *buffer, uint32_t length);

void markdown_ts_wasm_language_retain(const TSLanguage *self);
void markdown_ts_wasm_language_release(const TSLanguage *self);

#ifdef __cplusplus
}
#endif

#endif  // TREE_SITTER_WASM_H_
