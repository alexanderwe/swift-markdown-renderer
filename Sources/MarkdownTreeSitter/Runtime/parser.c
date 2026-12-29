#pragma clang diagnostic ignored "-Weverything"
#include <stdio.h>
#include <limits.h>
#include <stdbool.h>
#include <inttypes.h>
#include "tree_sitter/api.h"
#include "./alloc.h"
#include "./array.h"
#include "./error_costs.h"
#include "./get_changed_ranges.h"
#include "./language.h"
#include "./length.h"
#include "./lexer.h"
#include "./reduce_action.h"
#include "./reusable_node.h"
#include "./stack.h"
#include "./subtree.h"
#include "./tree.h"
#include "./ts_assert.h"
#include "./wasm_store.h"

#define LOG(...)                                                                            \
  if (self->lexer.logger.log || self->dot_graph_file) {                                     \
    snprintf(self->lexer.debug_buffer, TREE_SITTER_SERIALIZATION_BUFFER_SIZE, __VA_ARGS__); \
    markdown_ts_parser__log(self);                                                                   \
  }

#define LOG_LOOKAHEAD(symbol_name, size)                      \
  if (self->lexer.logger.log || self->dot_graph_file) {       \
    char *buf = self->lexer.debug_buffer;                     \
    const char *symbol = symbol_name;                         \
    int off = snprintf(                                       \
      buf,                                                    \
      TREE_SITTER_SERIALIZATION_BUFFER_SIZE,                  \
      "lexed_lookahead sym:"                                  \
    );                                                        \
    for (                                                     \
      uint32_t i = 0;                                         \
      symbol[i] != '\0'                                       \
      && off < TREE_SITTER_SERIALIZATION_BUFFER_SIZE;         \
      i++                                                     \
    ) {                                                       \
      switch (symbol[i]) {                                    \
      case '\t': buf[off++] = '\\'; buf[off++] = 't'; break;  \
      case '\n': buf[off++] = '\\'; buf[off++] = 'n'; break;  \
      case '\v': buf[off++] = '\\'; buf[off++] = 'v'; break;  \
      case '\f': buf[off++] = '\\'; buf[off++] = 'f'; break;  \
      case '\r': buf[off++] = '\\'; buf[off++] = 'r'; break;  \
      case '\\': buf[off++] = '\\'; buf[off++] = '\\'; break; \
      default:   buf[off++] = symbol[i]; break;               \
      }                                                       \
    }                                                         \
    snprintf(                                                 \
      buf + off,                                              \
      TREE_SITTER_SERIALIZATION_BUFFER_SIZE - off,            \
      ", size:%u",                                            \
      size                                                    \
    );                                                        \
    markdown_ts_parser__log(self);                                     \
  }

#define LOG_STACK()                                                              \
  if (self->dot_graph_file) {                                                    \
    markdown_ts_stack_print_dot_graph(self->stack, self->language, self->dot_graph_file); \
    fputs("\n\n", self->dot_graph_file);                                         \
  }

#define LOG_TREE(tree)                                                      \
  if (self->dot_graph_file) {                                               \
    markdown_ts_subtree_print_dot_graph(tree, self->language, self->dot_graph_file); \
    fputs("\n", self->dot_graph_file);                                      \
  }

#define SYM_NAME(symbol) markdown_ts_language_symbol_name(self->language, symbol)

#define TREE_NAME(tree) SYM_NAME(markdown_ts_subtree_symbol(tree))

static const uint32_t MAX_VERSION_COUNT = 6;
static const uint32_t MAX_VERSION_COUNT_OVERFLOW = 4;
static const uint32_t MAX_SUMMARY_DEPTH = 16;
static const uint32_t MAX_COST_DIFFERENCE = 18 * ERROR_COST_PER_SKIPPED_TREE;
static const uint32_t OP_COUNT_PER_PARSER_CALLBACK_CHECK = 100;

typedef struct {
  Subtree token;
  Subtree last_external_token;
  uint32_t byte_index;
} TokenCache;

struct TSParser {
  Lexer lexer;
  Stack *stack;
  SubtreePool tree_pool;
  const TSLanguage *language;
  TSWasmStore *wasm_store;
  ReduceActionSet reduce_actions;
  Subtree finished_tree;
  SubtreeArray trailing_extras;
  SubtreeArray trailing_extras2;
  SubtreeArray scratch_trees;
  TokenCache token_cache;
  ReusableNode reusable_node;
  void *external_scanner_payload;
  FILE *dot_graph_file;
  uint32_t accept_count;
  uint32_t operation_count;
  Subtree old_tree;
  TSRangeArray included_range_differences;
  TSParseOptions parse_options;
  TSParseState parse_state;
  uint32_t included_range_difference_index;
  bool has_scanner_error;
  bool canceled_balancing;
  bool has_error;
};

typedef struct {
  uint32_t cost;
  uint32_t node_count;
  int32_t dynamic_precedence;
  bool is_in_error;
} ErrorStatus;

typedef enum {
  ErrorComparisonTakeLeft,
  ErrorComparisonPreferLeft,
  ErrorComparisonNone,
  ErrorComparisonPreferRight,
  ErrorComparisonTakeRight,
} ErrorComparison;

typedef struct {
  const char *string;
  uint32_t length;
} TSStringInput;

// StringInput

static const char *markdown_ts_string_input_read(
  void *_self,
  uint32_t byte,
  TSPoint point,
  uint32_t *length
) {
  (void)point;
  TSStringInput *self = (TSStringInput *)_self;
  if (byte >= self->length) {
    *length = 0;
    return "";
  } else {
    *length = self->length - byte;
    return self->string + byte;
  }
}

// Parser - Private

static void markdown_ts_parser__log(TSParser *self) {
  if (self->lexer.logger.log) {
    self->lexer.logger.log(
      self->lexer.logger.payload,
      TSLogTypeParse,
      self->lexer.debug_buffer
    );
  }

  if (self->dot_graph_file) {
    fprintf(self->dot_graph_file, "graph {\nlabel=\"");
    for (char *chr = &self->lexer.debug_buffer[0]; *chr != 0; chr++) {
      if (*chr == '"' || *chr == '\\') fputc('\\', self->dot_graph_file);
      fputc(*chr, self->dot_graph_file);
    }
    fprintf(self->dot_graph_file, "\"\n}\n\n");
  }
}

// Whether `tree` is a node that matches nothing. Only a rule with `eof()` matches nothing, at the
// end of input, where the parser derives it again.
static inline bool markdown_ts_parser__is_empty_node(const TSParser *self, Subtree tree) {
  if (markdown_ts_subtree_child_count(tree) > 0) return false;
  TSSymbol symbol = markdown_ts_subtree_symbol(tree);
  return symbol >= self->language->token_count && symbol < self->language->symbol_count;
}

static bool markdown_ts_parser__breakdown_top_of_stack(
  TSParser *self,
  StackVersion version
) {
  bool did_break_down = false;
  bool pending = false;

  do {
    StackSliceArray pop = markdown_ts_stack_pop_pending(self->stack, version);
    if (!pop.size) break;

    did_break_down = true;
    pending = false;
    for (uint32_t i = 0; i < pop.size; i++) {
      StackSlice slice = *array_get(&pop, i);
      TSStateId state = markdown_ts_stack_state(self->stack, slice.version);
      Subtree parent = *array_front(&slice.subtrees);

      for (uint32_t j = 0, n = markdown_ts_subtree_child_count(parent); j < n; j++) {
        Subtree child = markdown_ts_subtree_children(parent)[j];
        // An empty node is at the end of input, and so is everything after it. Pushed, it would end
        // the breakdown before the child that the next token may continue.
        if (markdown_ts_parser__is_empty_node(self, child)) break;
        pending = markdown_ts_subtree_child_count(child) > 0;

        if (markdown_ts_subtree_is_error(child)) {
          state = ERROR_STATE;
        } else if (!markdown_ts_subtree_extra(child)) {
          state = markdown_ts_language_next_state(self->language, state, markdown_ts_subtree_symbol(child));
        }

        markdown_ts_subtree_retain(child);
        markdown_ts_stack_push(self->stack, slice.version, child, pending, state);
      }

      for (uint32_t j = 1; j < slice.subtrees.size; j++) {
        Subtree tree = *array_get(&slice.subtrees, j);
        markdown_ts_stack_push(self->stack, slice.version, tree, false, state);
      }

      markdown_ts_subtree_release(&self->tree_pool, parent);
      array_delete(&slice.subtrees);

      LOG("breakdown_top_of_stack tree:%s", TREE_NAME(parent));
      LOG_STACK();
    }
  } while (pending);

  return did_break_down;
}

static void markdown_ts_parser__breakdown_lookahead(
  TSParser *self,
  Subtree *lookahead,
  TSStateId state,
  ReusableNode *reusable_node
) {
  bool did_descend = false;
  Subtree tree = reusable_node_tree(reusable_node);
  while (markdown_ts_subtree_child_count(tree) > 0 && markdown_ts_subtree_parse_state(tree) != state) {
    LOG("state_mismatch sym:%s", TREE_NAME(tree));
    reusable_node_descend(reusable_node);
    tree = reusable_node_tree(reusable_node);
    did_descend = true;
  }

  if (did_descend) {
    markdown_ts_subtree_release(&self->tree_pool, *lookahead);
    *lookahead = tree;
    markdown_ts_subtree_retain(*lookahead);
  }
}

static ErrorComparison markdown_ts_parser__compare_versions(
  TSParser *self,
  ErrorStatus a,
  ErrorStatus b
) {
  (void)self;
  if (!a.is_in_error && b.is_in_error) {
    if (a.cost < b.cost) {
      return ErrorComparisonTakeLeft;
    } else {
      return ErrorComparisonPreferLeft;
    }
  }

  if (a.is_in_error && !b.is_in_error) {
    if (b.cost < a.cost) {
      return ErrorComparisonTakeRight;
    } else {
      return ErrorComparisonPreferRight;
    }
  }

  if (a.cost < b.cost) {
    if ((b.cost - a.cost) * (1 + a.node_count) > MAX_COST_DIFFERENCE) {
      return ErrorComparisonTakeLeft;
    } else {
      return ErrorComparisonPreferLeft;
    }
  }

  if (b.cost < a.cost) {
    if ((a.cost - b.cost) * (1 + b.node_count) > MAX_COST_DIFFERENCE) {
      return ErrorComparisonTakeRight;
    } else {
      return ErrorComparisonPreferRight;
    }
  }

  if (a.dynamic_precedence > b.dynamic_precedence) return ErrorComparisonPreferLeft;
  if (b.dynamic_precedence > a.dynamic_precedence) return ErrorComparisonPreferRight;
  return ErrorComparisonNone;
}

static ErrorStatus markdown_ts_parser__version_status(
  TSParser *self,
  StackVersion version
) {
  uint32_t cost = markdown_ts_stack_error_cost(self->stack, version);
  bool is_paused = markdown_ts_stack_is_paused(self->stack, version);
  if (is_paused) cost += ERROR_COST_PER_SKIPPED_TREE;
  return (ErrorStatus) {
    .cost = cost,
    .node_count = markdown_ts_stack_node_count_since_error(self->stack, version),
    .dynamic_precedence = markdown_ts_stack_dynamic_precedence(self->stack, version),
    .is_in_error = is_paused || markdown_ts_stack_state(self->stack, version) == ERROR_STATE
  };
}

static bool markdown_ts_parser__better_version_exists(
  TSParser *self,
  StackVersion version,
  bool is_in_error,
  uint32_t cost
) {
  if (self->finished_tree.ptr && markdown_ts_subtree_error_cost(self->finished_tree) <= cost) {
    return true;
  }

  Length position = markdown_ts_stack_position(self->stack, version);
  ErrorStatus status = {
    .cost = cost,
    .is_in_error = is_in_error,
    .dynamic_precedence = markdown_ts_stack_dynamic_precedence(self->stack, version),
    .node_count = markdown_ts_stack_node_count_since_error(self->stack, version),
  };

  for (StackVersion i = 0, n = markdown_ts_stack_version_count(self->stack); i < n; i++) {
    if (i == version ||
        !markdown_ts_stack_is_active(self->stack, i) ||
        markdown_ts_stack_position(self->stack, i).bytes < position.bytes) continue;
    ErrorStatus status_i = markdown_ts_parser__version_status(self, i);
    switch (markdown_ts_parser__compare_versions(self, status, status_i)) {
      case ErrorComparisonTakeRight:
        return true;
      case ErrorComparisonPreferRight:
        if (markdown_ts_stack_can_merge(self->stack, i, version)) return true;
        break;
      default:
        break;
    }
  }

  return false;
}

static bool markdown_ts_parser__call_main_lex_fn(TSParser *self, TSLexerMode lex_mode) {
  if (markdown_ts_language_is_wasm(self->language)) {
    return markdown_ts_wasm_store_call_lex_main(self->wasm_store, lex_mode.lex_state);
  } else {
    return self->language->lex_fn(&self->lexer.data, lex_mode.lex_state);
  }
}

static bool markdown_ts_parser__call_keyword_lex_fn(TSParser *self) {
  if (markdown_ts_language_is_wasm(self->language)) {
    return markdown_ts_wasm_store_call_lex_keyword(self->wasm_store, 0);
  } else {
    return self->language->keyword_lex_fn(&self->lexer.data, 0);
  }
}

static void markdown_ts_parser__external_scanner_create(
  TSParser *self
) {
  if (self->language && self->language->external_scanner.states) {
    if (markdown_ts_language_is_wasm(self->language)) {
      self->external_scanner_payload = (void *)(uintptr_t)markdown_ts_wasm_store_call_scanner_create(
        self->wasm_store
      );
      if (markdown_ts_wasm_store_has_error(self->wasm_store)) {
        self->has_scanner_error = true;
      }
    } else if (self->language->external_scanner.create) {
      self->external_scanner_payload = self->language->external_scanner.create();
    }
  }
}

static void markdown_ts_parser__external_scanner_destroy(
  TSParser *self
) {
  if (
    self->language &&
    self->external_scanner_payload &&
    self->language->external_scanner.destroy &&
    !markdown_ts_language_is_wasm(self->language)
  ) {
    self->language->external_scanner.destroy(
      self->external_scanner_payload
    );
  }
  self->external_scanner_payload = NULL;
}

static uint32_t markdown_ts_parser__external_scanner_serialize(
  TSParser *self
) {
  uint32_t length;
  if (markdown_ts_language_is_wasm(self->language)) {
    length = markdown_ts_wasm_store_call_scanner_serialize(
      self->wasm_store,
      (uintptr_t)self->external_scanner_payload,
      self->lexer.debug_buffer
    );
    if (markdown_ts_wasm_store_has_error(self->wasm_store)) {
      self->has_scanner_error = true;
    }
  } else {
    length = self->language->external_scanner.serialize(
      self->external_scanner_payload,
      self->lexer.debug_buffer
    );
  }
  markdown_ts_assert(length <= TREE_SITTER_SERIALIZATION_BUFFER_SIZE);
  return length;
}

static void markdown_ts_parser__external_scanner_deserialize(
  TSParser *self,
  Subtree external_token
) {
  const char *data = NULL;
  uint32_t length = 0;
  if (external_token.ptr) {
    data = markdown_ts_external_scanner_state_data(&external_token.ptr->external_scanner_state);
    length = external_token.ptr->external_scanner_state.length;
  }

  if (markdown_ts_language_is_wasm(self->language)) {
    markdown_ts_wasm_store_call_scanner_deserialize(
      self->wasm_store,
      (uintptr_t)self->external_scanner_payload,
      data,
      length
    );
    if (markdown_ts_wasm_store_has_error(self->wasm_store)) {
      self->has_scanner_error = true;
    }
  } else {
    self->language->external_scanner.deserialize(
      self->external_scanner_payload,
      data,
      length
    );
  }
}

static bool markdown_ts_parser__external_scanner_scan(
  TSParser *self,
  TSStateId external_lex_state
) {
  if (markdown_ts_language_is_wasm(self->language)) {
    bool result = markdown_ts_wasm_store_call_scanner_scan(
      self->wasm_store,
      (uintptr_t)self->external_scanner_payload,
      external_lex_state * self->language->external_token_count
    );
    if (markdown_ts_wasm_store_has_error(self->wasm_store)) {
      self->has_scanner_error = true;
    }
    return result;
  } else {
    const bool *valid_external_tokens = markdown_ts_language_enabled_external_tokens(
      self->language,
      external_lex_state
    );
    return self->language->external_scanner.scan(
      self->external_scanner_payload,
      &self->lexer.data,
      valid_external_tokens
    );
  }
}

static bool markdown_ts_parser__can_reuse_first_leaf(
  TSParser *self,
  TSStateId state,
  Subtree tree,
  TableEntry *table_entry
) {
  TSSymbol leaf_symbol = markdown_ts_subtree_leaf_symbol(tree);
  TSStateId leaf_state = markdown_ts_subtree_leaf_parse_state(tree);
  TSLexerMode current_lex_mode = markdown_ts_language_lex_mode_for_state(self->language, state);
  TSLexerMode leaf_lex_mode = markdown_ts_language_lex_mode_for_state(self->language, leaf_state);

  // At the end of a non-terminal extra node, the lexer normally returns
  // NULL, which indicates that the parser should look for a reduce action
  // at symbol `0`. Avoid reusing tokens in this situation to ensure that
  // the same thing happens when incrementally reparsing.
  if (current_lex_mode.lex_state == (uint16_t)(-1)) return false;

  // If the token was created in a state with the same set of lookaheads, it is reusable.
  if (
    table_entry->action_count > 0 &&
    leaf_lex_mode.lex_state == current_lex_mode.lex_state &&
    leaf_lex_mode.external_lex_state == current_lex_mode.external_lex_state &&
    leaf_lex_mode.reserved_word_set_id == current_lex_mode.reserved_word_set_id &&
    (
      leaf_symbol != self->language->keyword_capture_token ||
      (!markdown_ts_subtree_is_keyword(tree) && markdown_ts_subtree_parse_state(tree) == state)
    )
  ) return true;

  // Empty tokens are not reusable in states with different lookaheads.
  if (markdown_ts_subtree_size(tree).bytes == 0 && leaf_symbol != markdown_ts_builtin_sym_end) return false;

  // If the current state allows external tokens or other tokens that conflict with this
  // token, this token is not reusable. Neither is the word token if it was lexed under a
  // different reserved word set.
  return
    current_lex_mode.external_lex_state == 0 &&
    table_entry->is_reusable &&
    (
      leaf_symbol != self->language->keyword_capture_token ||
      leaf_lex_mode.reserved_word_set_id == current_lex_mode.reserved_word_set_id
    );
}

static Subtree markdown_ts_parser__lex(
  TSParser *self,
  StackVersion version,
  TSStateId parse_state
) {
  TSLexerMode lex_mode = markdown_ts_language_lex_mode_for_state(self->language, parse_state);
  if (lex_mode.lex_state == (uint16_t)-1) {
    LOG("no_lookahead_after_non_terminal_extra");
    return NULL_SUBTREE;
  }

  const Length start_position = markdown_ts_stack_position(self->stack, version);
  const Subtree external_token = markdown_ts_stack_last_external_token(self->stack, version);

  bool found_external_token = false;
  bool error_mode = parse_state == ERROR_STATE;
  bool skipped_error = false;
  bool called_get_column = false;
  int32_t first_error_character = 0;
  Length error_start_position = length_zero();
  Length error_end_position = length_zero();
  uint32_t lookahead_end_byte = 0;
  uint32_t external_scanner_state_len = 0;
  bool external_scanner_state_changed = false;
  markdown_ts_lexer_reset(&self->lexer, start_position);

  for (;;) {
    bool found_token = false;
    Length current_position = self->lexer.current_position;
    ColumnData column_data = self->lexer.column_data;

    if (lex_mode.external_lex_state != 0) {
      LOG(
        "lex_external state:%d, row:%u, column:%u",
        lex_mode.external_lex_state,
        current_position.extent.row,
        current_position.extent.column
      );
      markdown_ts_lexer_start(&self->lexer);
      markdown_ts_parser__external_scanner_deserialize(self, external_token);
      found_token = markdown_ts_parser__external_scanner_scan(self, lex_mode.external_lex_state);
      called_get_column |= self->lexer.did_get_column;
      if (self->has_scanner_error) return NULL_SUBTREE;
      markdown_ts_lexer_finish(&self->lexer, &lookahead_end_byte);

      if (found_token) {
        external_scanner_state_len = markdown_ts_parser__external_scanner_serialize(self);
        external_scanner_state_changed = !markdown_ts_external_scanner_state_eq(
          markdown_ts_subtree_external_scanner_state(external_token),
          self->lexer.debug_buffer,
          external_scanner_state_len
        );

        // Avoid infinite loops caused by the external scanner returning empty tokens.
        // Empty tokens are needed in some circumstances, e.g. indent/dedent tokens
        // in Python. Ignore the following classes of empty tokens:
        //
        // * Tokens produced during error recovery. When recovering from an error,
        //   all tokens are allowed, so it's easy to accidentally return unwanted
        //   empty tokens.
        // * Tokens that are marked as 'extra' in the grammar. These don't change
        //   the parse state, so they would definitely cause an infinite loop.
        if (
          self->lexer.token_end_position.bytes <= current_position.bytes &&
          !external_scanner_state_changed
        ) {
          TSSymbol symbol = self->language->external_scanner.symbol_map[self->lexer.data.result_symbol];
          TSStateId next_parse_state = markdown_ts_language_next_state(self->language, parse_state, symbol);
          bool token_is_extra = (next_parse_state == parse_state);
          if (error_mode || !markdown_ts_stack_has_advanced_since_error(self->stack, version) || token_is_extra) {
            LOG(
              "ignore_empty_external_token symbol:%s",
              SYM_NAME(self->language->external_scanner.symbol_map[self->lexer.data.result_symbol])
            );
            found_token = false;
          }
        }
      }

      if (found_token) {
        found_external_token = true;
        break;
      }

      markdown_ts_lexer_reset(&self->lexer, current_position);
      self->lexer.column_data = column_data;
    }

    LOG(
      "lex_internal state:%d, row:%u, column:%u",
      lex_mode.lex_state,
      current_position.extent.row,
      current_position.extent.column
    );
    markdown_ts_lexer_start(&self->lexer);
    found_token = markdown_ts_parser__call_main_lex_fn(self, lex_mode);
    markdown_ts_lexer_finish(&self->lexer, &lookahead_end_byte);
    if (found_token) break;

    if (!error_mode) {
      error_mode = true;
      lex_mode = markdown_ts_language_lex_mode_for_state(self->language, ERROR_STATE);
      markdown_ts_lexer_reset(&self->lexer, start_position);
      continue;
    }

    if (!skipped_error) {
      LOG("skip_unrecognized_character");
      skipped_error = true;
      error_start_position = self->lexer.token_start_position;
      error_end_position = self->lexer.token_start_position;
      first_error_character = self->lexer.data.lookahead;
    }

    if (self->lexer.current_position.bytes == error_end_position.bytes) {
      if (self->lexer.data.eof(&self->lexer.data)) {
        self->lexer.data.result_symbol = markdown_ts_builtin_sym_error;
        break;
      }
      self->lexer.data.advance(&self->lexer.data, false);
    }

    error_end_position = self->lexer.current_position;
  }

  Subtree result;
  if (skipped_error) {
    Length padding = length_sub(error_start_position, start_position);
    Length size = length_sub(error_end_position, error_start_position);
    uint32_t lookahead_bytes = lookahead_end_byte - error_end_position.bytes;
    result = markdown_ts_subtree_new_error(
      &self->tree_pool,
      first_error_character,
      padding,
      size,
      lookahead_bytes,
      parse_state,
      self->language
    );
  } else {
    bool is_keyword = false;
    TSSymbol symbol = self->lexer.data.result_symbol;
    Length padding = length_sub(self->lexer.token_start_position, start_position);
    Length size = length_sub(self->lexer.token_end_position, self->lexer.token_start_position);
    uint32_t lookahead_bytes = lookahead_end_byte - self->lexer.token_end_position.bytes;

    if (found_external_token) {
      symbol = self->language->external_scanner.symbol_map[symbol];
    } else if (symbol == self->language->keyword_capture_token && symbol != 0) {
      uint32_t end_byte = self->lexer.token_end_position.bytes;
      markdown_ts_lexer_reset(&self->lexer, self->lexer.token_start_position);
      markdown_ts_lexer_start(&self->lexer);

      is_keyword = markdown_ts_parser__call_keyword_lex_fn(self);

      if (
        is_keyword &&
        self->lexer.token_end_position.bytes == end_byte &&
        (
          markdown_ts_language_has_actions(self->language, parse_state, self->lexer.data.result_symbol) ||
          markdown_ts_language_is_reserved_word(self->language, parse_state, self->lexer.data.result_symbol)
        )
      ) {
        symbol = self->lexer.data.result_symbol;
      }
    }

    result = markdown_ts_subtree_new_leaf(
      &self->tree_pool,
      symbol,
      padding,
      size,
      lookahead_bytes,
      parse_state,
      found_external_token,
      called_get_column,
      is_keyword,
      false,
      self->language
    );

    if (found_external_token) {
      MutableSubtree mut_result = markdown_ts_subtree_to_mut_unsafe(result);
      markdown_ts_external_scanner_state_init(
        &mut_result.ptr->external_scanner_state,
        self->lexer.debug_buffer,
        external_scanner_state_len
      );
      mut_result.ptr->has_external_scanner_state_change = external_scanner_state_changed;
    }
  }

  LOG_LOOKAHEAD(
    SYM_NAME(markdown_ts_subtree_symbol(result)),
    markdown_ts_subtree_total_size(result).bytes
  );
  return result;
}

static Subtree markdown_ts_parser__get_cached_token(
  TSParser *self,
  TSStateId state,
  uint32_t position,
  Subtree last_external_token,
  TableEntry *table_entry
) {
  TokenCache *cache = &self->token_cache;
  if (
    cache->token.ptr && cache->byte_index == position &&
    markdown_ts_subtree_external_scanner_state_eq(cache->last_external_token, last_external_token)
  ) {
    markdown_ts_language_table_entry(self->language, state, markdown_ts_subtree_symbol(cache->token), table_entry);
    if (markdown_ts_parser__can_reuse_first_leaf(self, state, cache->token, table_entry)) {
      markdown_ts_subtree_retain(cache->token);
      return cache->token;
    }
  }
  return NULL_SUBTREE;
}

static void markdown_ts_parser__set_cached_token(
  TSParser *self,
  uint32_t byte_index,
  Subtree last_external_token,
  Subtree token
) {
  TokenCache *cache = &self->token_cache;
  if (token.ptr) markdown_ts_subtree_retain(token);
  if (last_external_token.ptr) markdown_ts_subtree_retain(last_external_token);
  if (cache->token.ptr) markdown_ts_subtree_release(&self->tree_pool, cache->token);
  if (cache->last_external_token.ptr) markdown_ts_subtree_release(&self->tree_pool, cache->last_external_token);
  cache->token = token;
  cache->byte_index = byte_index;
  cache->last_external_token = last_external_token;
}

static bool markdown_ts_parser__has_included_range_difference(
  const TSParser *self,
  uint32_t start_position,
  uint32_t end_position
) {
  return markdown_ts_range_array_intersects(
    &self->included_range_differences,
    self->included_range_difference_index,
    start_position,
    end_position
  );
}

static Subtree markdown_ts_parser__reuse_node(
  TSParser *self,
  StackVersion version,
  TSStateId *state,
  uint32_t position,
  Subtree last_external_token,
  TableEntry *table_entry
) {
  Subtree result;
  while ((result = reusable_node_tree(&self->reusable_node)).ptr) {
    uint32_t byte_offset = reusable_node_byte_offset(&self->reusable_node);
    uint32_t end_byte_offset = byte_offset + markdown_ts_subtree_total_bytes(result);

    // Do not reuse an EOF node if the included ranges array has changes
    // later on in the file.
    if (markdown_ts_subtree_is_eof(result)) end_byte_offset = UINT32_MAX;

    if (byte_offset > position) {
      LOG("before_reusable_node symbol:%s", TREE_NAME(result));
      break;
    }

    if (byte_offset < position) {
      LOG("past_reusable_node symbol:%s", TREE_NAME(result));
      if (end_byte_offset <= position || !reusable_node_descend(&self->reusable_node)) {
        reusable_node_advance(&self->reusable_node);
      }
      continue;
    }

    if (!markdown_ts_subtree_external_scanner_state_eq(self->reusable_node.last_external_token, last_external_token)) {
      LOG("reusable_node_has_different_external_scanner_state symbol:%s", TREE_NAME(result));
      reusable_node_advance(&self->reusable_node);
      continue;
    }

    const char *reason = NULL;
    if (markdown_ts_subtree_has_changes(result)) {
      reason = "has_changes";
    } else if (markdown_ts_subtree_is_error(result)) {
      reason = "is_error";
    } else if (markdown_ts_subtree_missing(result)) {
      reason = "is_missing";
    } else if (markdown_ts_subtree_is_fragile(result)) {
      reason = "is_fragile";
    } else if (markdown_ts_parser__has_included_range_difference(
                 self,
                 byte_offset,
                 markdown_ts_subtree_is_eof(result)
                   ? end_byte_offset
                   : end_byte_offset + markdown_ts_subtree_lookahead_bytes(result)
               )) {
      reason = "contains_different_included_range";
    }

    if (reason) {
      LOG("cant_reuse_node_%s tree:%s", reason, TREE_NAME(result));
      if (!reusable_node_descend(&self->reusable_node)) {
        reusable_node_advance(&self->reusable_node);
        markdown_ts_parser__breakdown_top_of_stack(self, version);
        *state = markdown_ts_stack_state(self->stack, version);
      } else if (markdown_ts_subtree_extra(result)) {
        // Inside a non-terminal extra, a breakdown can't reach a reused node before the extra, so
        // break that node down now: where it ends depended on the token after the extra.
        markdown_ts_parser__breakdown_top_of_stack(self, version);
        *state = markdown_ts_stack_state(self->stack, version);
      }
      continue;
    }

    TSSymbol leaf_symbol = markdown_ts_subtree_leaf_symbol(result);

    // A node that matches nothing has no first token, only itself, and so does a node that starts
    // with one. Only a rule with `eof()` matches nothing, at the end of input, where the parser
    // derives it again, so skip it.
    if (leaf_symbol >= self->language->token_count && leaf_symbol < self->language->symbol_count) {
      LOG("cant_reuse_empty_node tree:%s", TREE_NAME(result));
      reusable_node_advance(&self->reusable_node);
      continue;
    }

    markdown_ts_language_table_entry(self->language, *state, leaf_symbol, table_entry);
    if (!markdown_ts_parser__can_reuse_first_leaf(self, *state, result, table_entry)) {
      LOG(
        "cant_reuse_node symbol:%s, first_leaf_symbol:%s",
        TREE_NAME(result),
        SYM_NAME(leaf_symbol)
      );
      if (markdown_ts_subtree_extra(result)) {
        // A fresh parse lexes this extra before reducing a reused node before it, and lexing it in
        // this later state can give a different token. Inside a non-terminal extra, a breakdown
        // couldn't reach that node either. So break it down now.
        markdown_ts_parser__breakdown_top_of_stack(self, version);
        *state = markdown_ts_stack_state(self->stack, version);
      }
      reusable_node_advance_past_leaf(&self->reusable_node);
      break;
    }

    LOG("reuse_node symbol:%s", TREE_NAME(result));
    markdown_ts_subtree_retain(result);
    return result;
  }

  return NULL_SUBTREE;
}

// Determine if a given tree should be replaced by an alternative tree.
//
// The decision is based on the trees' error costs (if any), their dynamic precedence,
// and finally, as a default, by a recursive comparison of the trees' symbols.
static bool markdown_ts_parser__select_tree(TSParser *self, Subtree left, Subtree right) {
  if (!left.ptr) return true;
  if (!right.ptr) return false;

  if (markdown_ts_subtree_error_cost(right) < markdown_ts_subtree_error_cost(left)) {
    LOG("select_smaller_error symbol:%s, over_symbol:%s", TREE_NAME(right), TREE_NAME(left));
    return true;
  }

  if (markdown_ts_subtree_error_cost(left) < markdown_ts_subtree_error_cost(right)) {
    LOG("select_smaller_error symbol:%s, over_symbol:%s", TREE_NAME(left), TREE_NAME(right));
    return false;
  }

  if (markdown_ts_subtree_dynamic_precedence(right) > markdown_ts_subtree_dynamic_precedence(left)) {
    LOG("select_higher_precedence symbol:%s, prec:%" PRId32 ", over_symbol:%s, other_prec:%" PRId32,
        TREE_NAME(right), markdown_ts_subtree_dynamic_precedence(right), TREE_NAME(left),
        markdown_ts_subtree_dynamic_precedence(left));
    return true;
  }

  if (markdown_ts_subtree_dynamic_precedence(left) > markdown_ts_subtree_dynamic_precedence(right)) {
    LOG("select_higher_precedence symbol:%s, prec:%" PRId32 ", over_symbol:%s, other_prec:%" PRId32,
        TREE_NAME(left), markdown_ts_subtree_dynamic_precedence(left), TREE_NAME(right),
        markdown_ts_subtree_dynamic_precedence(right));
    return false;
  }

  if (markdown_ts_subtree_error_cost(left) > 0) return true;

  int32_t comparison = markdown_ts_subtree_compare(left, right, &self->tree_pool);
  switch (comparison) {
    case -1:
      LOG("select_existing_earlier symbol:%s, over_symbol:%s", TREE_NAME(left), TREE_NAME(right));
      return false;
      break;
    case 1:
      LOG("select_new_earlier symbol:%s, over_symbol:%s", TREE_NAME(right), TREE_NAME(left));
      return true;
    default:
      LOG("select_existing symbol:%s, over_symbol:%s", TREE_NAME(left), TREE_NAME(right));
      return false;
  }
}

// Determine if a given tree's children should be replaced by an alternative
// array of children.
static bool markdown_ts_parser__select_children(
  TSParser *self,
  Subtree left,
  const SubtreeArray *children
) {
  array_assign(&self->scratch_trees, children);

  // Create a temporary subtree using the scratch trees array. This node does
  // not perform any allocation except for possibly growing the array to make
  // room for its own heap data. The scratch tree is never explicitly released,
  // so the same 'scratch trees' array can be reused again later.
  MutableSubtree scratch_tree = markdown_ts_subtree_new_node(
    markdown_ts_subtree_symbol(left),
    &self->scratch_trees,
    0,
    self->language
  );

  return markdown_ts_parser__select_tree(
    self,
    left,
    markdown_ts_subtree_from_mut(scratch_tree)
  );
}

static void markdown_ts_parser__shift(
  TSParser *self,
  StackVersion version,
  TSStateId state,
  Subtree lookahead,
  bool extra
) {
  bool is_leaf = markdown_ts_subtree_child_count(lookahead) == 0;
  Subtree subtree_to_push = lookahead;
  if (extra != markdown_ts_subtree_extra(lookahead) && is_leaf) {
    MutableSubtree result = markdown_ts_subtree_make_mut(&self->tree_pool, lookahead);
    markdown_ts_subtree_set_extra(&result, extra);
    subtree_to_push = markdown_ts_subtree_from_mut(result);
  }

  markdown_ts_stack_push(self->stack, version, subtree_to_push, !is_leaf, state);
  if (markdown_ts_subtree_has_external_tokens(subtree_to_push)) {
    markdown_ts_stack_set_last_external_token(
      self->stack, version, markdown_ts_subtree_last_external_token(subtree_to_push)
    );
  }
}

static StackVersion markdown_ts_parser__reduce(
  TSParser *self,
  StackVersion version,
  TSSymbol symbol,
  uint32_t count,
  int32_t dynamic_precedence,
  uint16_t production_id,
  bool is_fragile,
  bool end_of_non_terminal_extra
) {
  uint32_t initial_version_count = markdown_ts_stack_version_count(self->stack);
  // A tree that a version already finished competes with the versions left until they finish.
  bool has_competitors = initial_version_count > 1 || self->finished_tree.ptr;

  // Pop the given number of nodes from the given version of the parse stack.
  // If stack versions have previously merged, then there may be more than one
  // path back through the stack. For each path, create a new parent node to
  // contain the popped children, and push it onto the stack in place of the
  // children.
  StackSliceArray pop = markdown_ts_stack_pop_count(self->stack, version, count);
  uint32_t removed_version_count = 0;
  uint32_t halted_version_count = markdown_ts_stack_halted_version_count(self->stack);
  for (uint32_t i = 0; i < pop.size; i++) {
    StackSlice slice = *array_get(&pop, i);
    StackVersion slice_version = slice.version - removed_version_count;

    // This is where new versions are added to the parse stack. The versions
    // will all be sorted and truncated at the end of the outer parsing loop.
    // Allow the maximum version count to be temporarily exceeded, but only
    // by a limited threshold.
    if (slice_version > MAX_VERSION_COUNT + MAX_VERSION_COUNT_OVERFLOW + halted_version_count) {
      markdown_ts_stack_remove_version(self->stack, slice_version);
      markdown_ts_subtree_array_delete(&self->tree_pool, &slice.subtrees);
      removed_version_count++;
      while (i + 1 < pop.size) {
        LOG("aborting reduce with too many versions")
        StackSlice next_slice = *array_get(&pop, i + 1);
        if (next_slice.version != slice.version) break;
        markdown_ts_subtree_array_delete(&self->tree_pool, &next_slice.subtrees);
        i++;
      }
      continue;
    }

    // Extra tokens on top of the stack should not be included in this new parent
    // node. They will be re-pushed onto the stack after the parent node is
    // created and pushed.
    SubtreeArray children = slice.subtrees;
    markdown_ts_subtree_array_remove_trailing_extras(&children, &self->trailing_extras);

    MutableSubtree parent = markdown_ts_subtree_new_node(
      symbol, &children, production_id, self->language
    );

    // This pop operation may have caused multiple stack versions to collapse
    // into one, because they all diverged from a common state. In that case,
    // choose one of the arrays of trees to be the parent node's children, and
    // delete the rest of the tree arrays.
    while (i + 1 < pop.size) {
      StackSlice next_slice = *array_get(&pop, i + 1);
      if (next_slice.version != slice.version) break;
      i++;

      SubtreeArray next_slice_children = next_slice.subtrees;
      markdown_ts_subtree_array_remove_trailing_extras(&next_slice_children, &self->trailing_extras2);

      if (markdown_ts_parser__select_children(
        self,
        markdown_ts_subtree_from_mut(parent),
        &next_slice_children
      )) {
        markdown_ts_subtree_array_clear(&self->tree_pool, &self->trailing_extras);
        markdown_ts_subtree_release(&self->tree_pool, markdown_ts_subtree_from_mut(parent));
        array_swap(&self->trailing_extras, &self->trailing_extras2);
        parent = markdown_ts_subtree_new_node(
          symbol, &next_slice_children, production_id, self->language
        );
      } else {
        array_clear(&self->trailing_extras2);
        markdown_ts_subtree_array_delete(&self->tree_pool, &next_slice.subtrees);
      }
    }

    TSStateId state = markdown_ts_stack_state(self->stack, slice_version);
    TSStateId next_state = markdown_ts_language_next_state(self->language, state, symbol);
    if (end_of_non_terminal_extra && next_state == state) {
      parent.ptr->extra = true;
    }
    if (is_fragile || pop.size > 1 || has_competitors) {
      parent.ptr->fragile_left = true;
      parent.ptr->fragile_right = true;
      parent.ptr->parse_state = TS_TREE_STATE_NONE;
    } else {
      parent.ptr->parse_state = state;
    }
    parent.ptr->dynamic_precedence += dynamic_precedence;

    // Push the parent node onto the stack, along with any extra tokens that
    // were previously on top of the stack.
    markdown_ts_stack_push(self->stack, slice_version, markdown_ts_subtree_from_mut(parent), false, next_state);
    for (uint32_t j = 0; j < self->trailing_extras.size; j++) {
      markdown_ts_stack_push(self->stack, slice_version, *array_get(&self->trailing_extras, j), false, next_state);
    }

    for (StackVersion j = 0; j < slice_version; j++) {
      if (j == version) continue;
      if (markdown_ts_stack_merge(self->stack, j, slice_version)) {
        removed_version_count++;
        break;
      }
    }
  }

  // Return the first new stack version that was created.
  return markdown_ts_stack_version_count(self->stack) > initial_version_count
    ? initial_version_count
    : STACK_VERSION_NONE;
}

static void markdown_ts_parser__accept(
  TSParser *self,
  StackVersion version,
  Subtree lookahead
) {
  markdown_ts_assert(markdown_ts_subtree_is_eof(lookahead));
  markdown_ts_stack_push(self->stack, version, lookahead, false, 1);

  StackSliceArray pop = markdown_ts_stack_pop_all(self->stack, version);
  for (uint32_t i = 0; i < pop.size; i++) {
    SubtreeArray trees = array_get(&pop, i)->subtrees;

    Subtree root = NULL_SUBTREE;
    for (int64_t j = (int64_t)trees.size - 1; j >= 0; j--) {
      Subtree tree = *array_get(&trees, j);
      if (!markdown_ts_subtree_extra(tree)) {
        markdown_ts_assert(!tree.data.is_inline);
        uint32_t child_count = markdown_ts_subtree_child_count(tree);
        const Subtree *children = markdown_ts_subtree_children(tree);
        for (uint32_t k = 0; k < child_count; k++) {
          markdown_ts_subtree_retain(children[k]);
        }
        array_splice(&trees, j, 1, child_count, children);
        root = markdown_ts_subtree_from_mut(markdown_ts_subtree_new_node(
          markdown_ts_subtree_symbol(tree),
          &trees,
          tree.ptr->production_id,
          self->language
        ));
        markdown_ts_subtree_release(&self->tree_pool, tree);
        break;
      }
    }

    markdown_ts_assert(root.ptr);
    self->accept_count++;

    if (self->finished_tree.ptr) {
      if (markdown_ts_parser__select_tree(self, self->finished_tree, root)) {
        markdown_ts_subtree_release(&self->tree_pool, self->finished_tree);
        self->finished_tree = root;
      } else {
        markdown_ts_subtree_release(&self->tree_pool, root);
      }
    } else {
      self->finished_tree = root;
    }
  }

  markdown_ts_stack_remove_version(self->stack, array_get(&pop, 0)->version);
  markdown_ts_stack_halt(self->stack, version);
}

static bool markdown_ts_parser__process_candidate_recovery_actions(
  TSParser *self,
  const TSParseAction *actions,
  uint32_t action_count
) {
  bool has_shift_action = false;
  for (uint32_t i = 0; i < action_count; i++) {
    TSParseAction action = actions[i];
    switch (action.type) {
      case TSParseActionTypeShift:
      case TSParseActionTypeRecover:
        if (!action.shift.extra && !action.shift.repetition) has_shift_action = true;
        break;
      case TSParseActionTypeReduce:
        if (action.reduce.child_count > 0)
          markdown_ts_reduce_action_set_add(&self->reduce_actions, (ReduceAction) {
            .symbol = action.reduce.symbol,
            .count = action.reduce.child_count,
            .dynamic_precedence = action.reduce.dynamic_precedence,
            .production_id = action.reduce.production_id,
          });
        break;
      default:
        break;
    }
  }
  return has_shift_action;
}

static bool markdown_ts_parser__do_all_potential_reductions(
  TSParser *self,
  StackVersion starting_version,
  TSSymbol lookahead_symbol
) {
  uint32_t initial_version_count = markdown_ts_stack_version_count(self->stack);

  bool can_shift_lookahead_symbol = false;
  StackVersion version = starting_version;
  for (uint32_t i = 0; true; i++) {
    uint32_t version_count = markdown_ts_stack_version_count(self->stack);
    if (version >= version_count) break;

    bool merged = false;
    for (StackVersion j = initial_version_count; j < version; j++) {
      if (markdown_ts_stack_merge(self->stack, j, version)) {
        merged = true;
        break;
      }
    }
    if (merged) continue;

    TSStateId state = markdown_ts_stack_state(self->stack, version);
    bool has_shift_action = false;
    array_clear(&self->reduce_actions);

    if (lookahead_symbol != 0) {
      TableEntry entry;
      markdown_ts_language_table_entry(self->language, state, lookahead_symbol, &entry);
      has_shift_action = markdown_ts_parser__process_candidate_recovery_actions(self, entry.actions, entry.action_count);
    } else {
      LookaheadIterator iter = markdown_ts_language_lookaheads(self->language, state);
      while (markdown_ts_lookahead_iterator__next(&iter)) {
        // only terminal tokens are valid lookaheads for reduction decisions
        if (iter.symbol == markdown_ts_builtin_sym_end || iter.symbol >= self->language->token_count) continue;
        if (markdown_ts_parser__process_candidate_recovery_actions(self, iter.actions, iter.action_count))
          has_shift_action = true;
      }

      // Sort reduce_actions by symbol descending to ensure deterministic
      // ordering. The LookaheadIterator may visit symbols in a different
      // order than the original linear scan (group order vs symbol order
      // for small parse states), which can produce different orderings.
      // Since reductions are applied sequentially and the last reduction
      // version survives, the order affects error recovery outcomes.
      for (uint32_t j = 1; j < self->reduce_actions.size; j++) {
        ReduceAction key = self->reduce_actions.contents[j];
        int64_t k = (int64_t)j - 1;
        while (k >= 0 && self->reduce_actions.contents[k].symbol < key.symbol) {
          self->reduce_actions.contents[k + 1] = self->reduce_actions.contents[k];
          k--;
        }
        self->reduce_actions.contents[k + 1] = key;
      }
    }

    StackVersion reduction_version = STACK_VERSION_NONE;
    for (uint32_t j = 0; j < self->reduce_actions.size; j++) {
      ReduceAction action = *array_get(&self->reduce_actions, j);

      reduction_version = markdown_ts_parser__reduce(
        self, version, action.symbol, action.count,
        action.dynamic_precedence, action.production_id,
        true, false
      );
    }

    if (has_shift_action) {
      can_shift_lookahead_symbol = true;
    } else if (reduction_version != STACK_VERSION_NONE && i < MAX_VERSION_COUNT) {
      markdown_ts_stack_renumber_version(self->stack, reduction_version, version);
      continue;
    } else if (lookahead_symbol != 0) {
      markdown_ts_stack_remove_version(self->stack, version);
      // Removing this version shifts the next reduction version into its slot.
      // Check that version before advancing.
      continue;
    }

    if (version == starting_version) {
      version = version_count;
    } else {
      version++;
    }
  }

  return can_shift_lookahead_symbol;
}

static bool markdown_ts_parser__recover_to_state(
  TSParser *self,
  StackVersion version,
  uint32_t depth,
  TSStateId goal_state
) {
  StackSliceArray pop = markdown_ts_stack_pop_count(self->stack, version, depth);
  StackVersion previous_version = STACK_VERSION_NONE;

  for (uint32_t i = 0; i < pop.size; i++) {
    StackSlice slice = *array_get(&pop, i);

    if (slice.version == previous_version) {
      markdown_ts_subtree_array_delete(&self->tree_pool, &slice.subtrees);
      array_erase(&pop, i--);
      continue;
    }

    if (markdown_ts_stack_state(self->stack, slice.version) != goal_state) {
      markdown_ts_stack_halt(self->stack, slice.version);
      markdown_ts_subtree_array_delete(&self->tree_pool, &slice.subtrees);
      array_erase(&pop, i--);
      continue;
    }

    SubtreeArray error_trees = markdown_ts_stack_pop_error(self->stack, slice.version);
    if (error_trees.size > 0) {
      markdown_ts_assert(error_trees.size == 1);
      Subtree error_tree = *array_get(&error_trees, 0);
      uint32_t error_child_count = markdown_ts_subtree_child_count(error_tree);
      if (error_child_count > 0) {
        SubtreeArray nested = array_new();
        array_reserve(&nested, error_child_count);
        for (uint32_t j = 0; j < error_child_count; j++) {
          Subtree child = markdown_ts_subtree_children(error_tree)[j];
          markdown_ts_subtree_retain(child);
          array_push(&nested, child);
        }
        Subtree nested_error = markdown_ts_subtree_from_mut(markdown_ts_subtree_new_node(
          markdown_ts_builtin_sym_error_repeat, &nested, 0, self->language
        ));
        array_insert(&slice.subtrees, 0, nested_error);
      }
      markdown_ts_subtree_array_delete(&self->tree_pool, &error_trees);
    }

    markdown_ts_subtree_array_remove_trailing_extras(&slice.subtrees, &self->trailing_extras);

    if (slice.subtrees.size > 0) {
      Subtree error = markdown_ts_subtree_new_error_node(&slice.subtrees, true, self->language);
      markdown_ts_stack_push(self->stack, slice.version, error, false, goal_state);
    } else {
      array_delete(&slice.subtrees);
    }

    for (uint32_t j = 0; j < self->trailing_extras.size; j++) {
      Subtree tree = *array_get(&self->trailing_extras, j);
      markdown_ts_stack_push(self->stack, slice.version, tree, false, goal_state);
    }

    previous_version = slice.version;
  }

  return previous_version != STACK_VERSION_NONE;
}

static void markdown_ts_parser__recover(
  TSParser *self,
  StackVersion version,
  Subtree lookahead
) {
  bool did_recover = false;
  uint32_t previous_version_count = markdown_ts_stack_version_count(self->stack);
  Length position = markdown_ts_stack_position(self->stack, version);
  StackSummary *summary = markdown_ts_stack_get_summary(self->stack, version);
  uint32_t node_count_since_error = markdown_ts_stack_node_count_since_error(self->stack, version);
  uint32_t current_error_cost = markdown_ts_stack_error_cost(self->stack, version);

  // When the parser is in the error state, there are two strategies for recovering with a
  // given lookahead token:
  // 1. Find a previous state on the stack in which that lookahead token would be valid. Then,
  //    create a new stack version that is in that state again. This entails popping all of the
  //    subtrees that have been pushed onto the stack since that previous state, and wrapping
  //    them in an ERROR node.
  // 2. Wrap the lookahead token in an ERROR node, push that ERROR node onto the stack, and
  //    move on to the next lookahead token, remaining in the error state.
  //
  // First, try the strategy 1. Upon entering the error state, the parser recorded a summary
  // of the previous parse states and their depths. Look at each state in the summary, to see
  // if the current lookahead token would be valid in that state.
  if (summary && !markdown_ts_subtree_is_error(lookahead)) {
    for (uint32_t i = 0; i < summary->size; i++) {
      StackSummaryEntry entry = *array_get(summary, i);

      if (entry.state == ERROR_STATE) continue;
      if (entry.position.bytes == position.bytes) continue;
      uint32_t depth = entry.depth;
      if (node_count_since_error > 0) depth++;

      // Do not recover in ways that create redundant stack versions.
      bool would_merge = false;
      for (uint32_t j = 0; j < previous_version_count; j++) {
        if (
          markdown_ts_stack_state(self->stack, j) == entry.state &&
          markdown_ts_stack_position(self->stack, j).bytes == position.bytes
        ) {
          would_merge = true;
          break;
        }
      }
      if (would_merge) continue;

      // Do not recover if the result would clearly be worse than some existing stack version.
      uint32_t new_cost =
        current_error_cost +
        entry.depth * ERROR_COST_PER_SKIPPED_TREE +
        (position.bytes - entry.position.bytes) * ERROR_COST_PER_SKIPPED_CHAR +
        (position.extent.row - entry.position.extent.row) * ERROR_COST_PER_SKIPPED_LINE;
      if (markdown_ts_parser__better_version_exists(self, version, false, new_cost)) break;

      // If the current lookahead token is valid in some previous state, recover to that state.
      // Then stop looking for further recoveries.
      if (markdown_ts_language_has_actions(self->language, entry.state, markdown_ts_subtree_symbol(lookahead))) {
        if (markdown_ts_parser__recover_to_state(self, version, depth, entry.state)) {
          did_recover = true;
          LOG("recover_to_previous state:%u, depth:%u", entry.state, depth);
          LOG_STACK();
          break;
        }
      }
    }
  }

  // In the process of attempting to recover, some stack versions may have been created
  // and subsequently halted. Remove those versions.
  for (uint32_t i = previous_version_count; i < markdown_ts_stack_version_count(self->stack); i++) {
    if (!markdown_ts_stack_is_active(self->stack, i)) {
      LOG("removed paused version:%u", i);
      markdown_ts_stack_remove_version(self->stack, i--);
      LOG_STACK();
    }
  }

  // If the parser is still in the error state at the end of the file, just wrap everything
  // in an ERROR node and terminate.
  if (markdown_ts_subtree_is_eof(lookahead)) {
    LOG("recover_eof");
    SubtreeArray children = array_new();
    Subtree parent = markdown_ts_subtree_new_error_node(&children, false, self->language);
    markdown_ts_stack_push(self->stack, version, parent, false, 1);
    markdown_ts_parser__accept(self, version, lookahead);
    return;
  }

  // If strategy 1 succeeded, a new stack version will have been created which is able to handle
  // the current lookahead token. Now, in addition, try strategy 2 described above: skip the
  // current lookahead token by wrapping it in an ERROR node.

  // Don't pursue this additional strategy if there are already too many stack versions.
  if (did_recover && markdown_ts_stack_version_count(self->stack) > MAX_VERSION_COUNT) {
    markdown_ts_stack_halt(self->stack, version);
    markdown_ts_subtree_release(&self->tree_pool, lookahead);
    return;
  }

  if (
    did_recover &&
    markdown_ts_subtree_has_external_scanner_state_change(lookahead)
  ) {
    markdown_ts_stack_halt(self->stack, version);
    markdown_ts_subtree_release(&self->tree_pool, lookahead);
    return;
  }

  // Do not recover if the result would clearly be worse than some existing stack version.
  uint32_t new_cost =
    current_error_cost + ERROR_COST_PER_SKIPPED_TREE +
    markdown_ts_subtree_total_bytes(lookahead) * ERROR_COST_PER_SKIPPED_CHAR +
    markdown_ts_subtree_total_size(lookahead).extent.row * ERROR_COST_PER_SKIPPED_LINE;
  if (markdown_ts_parser__better_version_exists(self, version, false, new_cost)) {
    markdown_ts_stack_halt(self->stack, version);
    markdown_ts_subtree_release(&self->tree_pool, lookahead);
    return;
  }

  // If the current lookahead token is an extra token, mark it as extra. This means it won't
  // be counted in error cost calculations.
  uint32_t n;
  const TSParseAction *actions = markdown_ts_language_actions(self->language, 1, markdown_ts_subtree_symbol(lookahead), &n);
  if (n > 0 && actions[n - 1].type == TSParseActionTypeShift && actions[n - 1].shift.extra) {
    MutableSubtree mutable_lookahead = markdown_ts_subtree_make_mut(&self->tree_pool, lookahead);
    markdown_ts_subtree_set_extra(&mutable_lookahead, true);
    lookahead = markdown_ts_subtree_from_mut(mutable_lookahead);
  }

  // Wrap the lookahead token in an ERROR.
  LOG("skip_token symbol:%s", TREE_NAME(lookahead));
  SubtreeArray children = array_new();
  array_reserve(&children, 1);
  array_push(&children, lookahead);
  MutableSubtree error_repeat = markdown_ts_subtree_new_node(
    markdown_ts_builtin_sym_error_repeat,
    &children,
    0,
    self->language
  );

  // If other tokens have already been skipped, so there is already an ERROR at the top of the
  // stack, then pop that ERROR off the stack and wrap the two ERRORs together into one larger
  // ERROR.
  if (node_count_since_error > 0) {
    StackSliceArray pop = markdown_ts_stack_pop_count(self->stack, version, 1);

    // TODO: Figure out how to make this condition occur.
    // See https://github.com/atom/atom/issues/18450#issuecomment-439579778
    // If multiple stack versions have merged at this point, just pick one of the errors
    // arbitrarily and discard the rest.
    if (pop.size > 1) {
      for (uint32_t i = 1; i < pop.size; i++) {
        markdown_ts_subtree_array_delete(&self->tree_pool, &array_get(&pop, i)->subtrees);
      }
      while (markdown_ts_stack_version_count(self->stack) > array_get(&pop, 0)->version + 1) {
        markdown_ts_stack_remove_version(self->stack, array_get(&pop, 0)->version + 1);
      }
    }

    markdown_ts_stack_renumber_version(self->stack, array_get(&pop, 0)->version, version);
    array_push(&array_get(&pop, 0)->subtrees, markdown_ts_subtree_from_mut(error_repeat));
    error_repeat = markdown_ts_subtree_new_node(
      markdown_ts_builtin_sym_error_repeat,
      &array_get(&pop, 0)->subtrees,
      0,
      self->language
    );
  }

  // Push the new ERROR onto the stack.
  markdown_ts_stack_push(self->stack, version, markdown_ts_subtree_from_mut(error_repeat), false, ERROR_STATE);
  if (markdown_ts_subtree_has_external_tokens(lookahead)) {
    markdown_ts_stack_set_last_external_token(
      self->stack, version, markdown_ts_subtree_last_external_token(lookahead)
    );
  }

  bool has_error = true;
  for (uint32_t i = 0; i < markdown_ts_stack_version_count(self->stack); i++) {
    ErrorStatus status = markdown_ts_parser__version_status(self, i);
    if (!status.is_in_error) {
      has_error = false;
      break;
    }
  }
  self->has_error = has_error;
}

static void markdown_ts_parser__handle_error(
  TSParser *self,
  StackVersion version,
  Subtree lookahead
) {
  uint32_t previous_version_count = markdown_ts_stack_version_count(self->stack);

  // Perform any reductions that can happen in this state, regardless of the lookahead. After
  // skipping one or more invalid tokens, the parser might find a token that would have allowed
  // a reduction to take place.
  markdown_ts_parser__do_all_potential_reductions(self, version, 0);
  uint32_t version_count = markdown_ts_stack_version_count(self->stack);
  Length position = markdown_ts_stack_position(self->stack, version);

  // Push a discontinuity onto the stack. Merge all of the stack versions that
  // were created in the previous step.
  bool did_insert_missing_token = false;
  for (StackVersion v = version; v < version_count;) {
    if (!did_insert_missing_token) {
      TSStateId state = markdown_ts_stack_state(self->stack, v);
      for (
        TSSymbol missing_symbol = 1;
        missing_symbol < (uint16_t)self->language->token_count;
        missing_symbol++
      ) {
        TSStateId state_after_missing_symbol = markdown_ts_language_next_state(
          self->language, state, missing_symbol
        );
        if (state_after_missing_symbol == 0 || state_after_missing_symbol == state) {
          continue;
        }

        if (markdown_ts_language_has_reduce_action(
          self->language,
          state_after_missing_symbol,
          markdown_ts_subtree_leaf_symbol(lookahead)
        )) {
          // In case the parser is currently outside of any included range, the lexer will
          // snap to the beginning of the next included range. The missing token's padding
          // must be assigned to position it within the next included range.
          markdown_ts_lexer_reset(&self->lexer, position);
          markdown_ts_lexer_mark_end(&self->lexer);
          Length padding = length_sub(self->lexer.token_end_position, position);
          uint32_t lookahead_bytes = markdown_ts_subtree_total_bytes(lookahead) + markdown_ts_subtree_lookahead_bytes(lookahead);

          StackVersion version_with_missing_tree = markdown_ts_stack_copy_version(self->stack, v);
          Subtree missing_tree = markdown_ts_subtree_new_missing_leaf(
            &self->tree_pool, missing_symbol, state,
            padding, lookahead_bytes,
            self->language
          );
          markdown_ts_stack_push(
            self->stack, version_with_missing_tree,
            missing_tree, false,
            state_after_missing_symbol
          );

          if (markdown_ts_parser__do_all_potential_reductions(
            self, version_with_missing_tree,
            markdown_ts_subtree_leaf_symbol(lookahead)
          )) {
            LOG(
              "recover_with_missing symbol:%s, state:%u",
              SYM_NAME(missing_symbol),
              markdown_ts_stack_state(self->stack, version_with_missing_tree)
            );
            did_insert_missing_token = true;
            break;
          }
        }
      }
    }

    markdown_ts_stack_push(self->stack, v, NULL_SUBTREE, false, ERROR_STATE);
    v = (v == version) ? previous_version_count : v + 1;
  }

  for (uint32_t i = previous_version_count; i < version_count; i++) {
    bool did_merge = markdown_ts_stack_merge(self->stack, version, previous_version_count);
    markdown_ts_assert(did_merge);
  }

  markdown_ts_stack_record_summary(self->stack, version, MAX_SUMMARY_DEPTH);

  // Begin recovery with the current lookahead node, rather than waiting for the
  // next turn of the parse loop. This ensures that the tree accounts for the
  // current lookahead token's "lookahead bytes" value, which describes how far
  // the lexer needed to look ahead beyond the content of the token in order to
  // recognize it.
  if (markdown_ts_subtree_child_count(lookahead) > 0) {
    markdown_ts_parser__breakdown_lookahead(self, &lookahead, ERROR_STATE, &self->reusable_node);
  }
  markdown_ts_parser__recover(self, version, lookahead);

  LOG_STACK();
}

static bool markdown_ts_parser__check_progress(TSParser *self, Subtree *lookahead, const uint32_t *position, uint32_t operations) {
  self->operation_count += operations;
  if (self->operation_count >= OP_COUNT_PER_PARSER_CALLBACK_CHECK) {
    self->operation_count = 0;
  }
  if (position != NULL) {
    self->parse_state.current_byte_offset = *position;
    self->parse_state.has_error = self->has_error;
  }
  if (
    self->operation_count == 0 &&
    (self->parse_options.progress_callback && self->parse_options.progress_callback(&self->parse_state))
  ) {
    if (lookahead && lookahead->ptr) {
      markdown_ts_subtree_release(&self->tree_pool, *lookahead);
    }
    return false;
  }
  return true;
}

static bool markdown_ts_parser__advance(
  TSParser *self,
  StackVersion version,
  bool allow_node_reuse
) {
  TSStateId state = markdown_ts_stack_state(self->stack, version);
  uint32_t position = markdown_ts_stack_position(self->stack, version).bytes;
  Subtree last_external_token = markdown_ts_stack_last_external_token(self->stack, version);

  bool did_reuse = true;
  Subtree lookahead = NULL_SUBTREE;
  TableEntry table_entry = {.action_count = 0};

  // If possible, reuse a node from the previous syntax tree.
  if (allow_node_reuse) {
    lookahead = markdown_ts_parser__reuse_node(
      self, version, &state, position, last_external_token, &table_entry
    );
  }

  // If no node from the previous syntax tree could be reused, then try to
  // reuse the token previously returned by the lexer.
  if (!lookahead.ptr) {
    did_reuse = false;
    lookahead = markdown_ts_parser__get_cached_token(
      self, state, position, last_external_token, &table_entry
    );
  }

  bool needs_lex = !lookahead.ptr;
  for (;;) {
    // Otherwise, re-run the lexer.
    if (needs_lex) {
      needs_lex = false;
      lookahead = markdown_ts_parser__lex(self, version, state);
      if (self->has_scanner_error) return false;

      if (lookahead.ptr) {
        markdown_ts_parser__set_cached_token(self, position, last_external_token, lookahead);
        markdown_ts_language_table_entry(self->language, state, markdown_ts_subtree_symbol(lookahead), &table_entry);
      }

      // When parsing a non-terminal extra, a null lookahead indicates the
      // end of the rule. The reduction is stored in the EOF table entry.
      // After the reduction, the lexer needs to be run again.
      else {
        markdown_ts_language_table_entry(self->language, state, markdown_ts_builtin_sym_end, &table_entry);
      }
    }

    // If a progress callback was provided, then check every
    // time a fixed number of parse actions has been processed.
    if (!markdown_ts_parser__check_progress(self, &lookahead, &position, 1)) {
      return false;
    }

    // Process each parse action for the current lookahead token in
    // the current state. If there are multiple actions, then this is
    // an ambiguous state. REDUCE actions always create a new stack
    // version, whereas SHIFT actions update the existing stack version
    // and terminate this loop.
    bool did_reduce = false;
    StackVersion last_reduction_version = STACK_VERSION_NONE;
    for (uint32_t i = 0; i < table_entry.action_count; i++) {
      TSParseAction action = table_entry.actions[i];

      switch (action.type) {
        case TSParseActionTypeShift: {
          if (action.shift.repetition) break;
          TSStateId next_state;
          if (action.shift.extra) {
            next_state = state;
            LOG("shift_extra");
          } else {
            next_state = action.shift.state;
            LOG("shift state:%u", next_state);
          }

          if (markdown_ts_subtree_child_count(lookahead) > 0) {
            markdown_ts_parser__breakdown_lookahead(self, &lookahead, state, &self->reusable_node);
            next_state = markdown_ts_language_next_state(self->language, state, markdown_ts_subtree_symbol(lookahead));
          }

          markdown_ts_parser__shift(self, version, next_state, lookahead, action.shift.extra);
          if (did_reuse) reusable_node_advance(&self->reusable_node);
          return true;
        }

        case TSParseActionTypeReduce: {
          bool is_fragile = table_entry.action_count > 1;
          bool end_of_non_terminal_extra = lookahead.ptr == NULL;
          LOG("reduce sym:%s, child_count:%u", SYM_NAME(action.reduce.symbol), action.reduce.child_count);
          StackVersion reduction_version = markdown_ts_parser__reduce(
            self, version, action.reduce.symbol, action.reduce.child_count,
            action.reduce.dynamic_precedence, action.reduce.production_id,
            is_fragile, end_of_non_terminal_extra
          );
          did_reduce = true;
          if (reduction_version != STACK_VERSION_NONE) {
            last_reduction_version = reduction_version;
          }
          break;
        }

        case TSParseActionTypeAccept: {
          LOG("accept");
          markdown_ts_parser__accept(self, version, lookahead);
          return true;
        }

        case TSParseActionTypeRecover: {
          if (markdown_ts_subtree_child_count(lookahead) > 0) {
            markdown_ts_parser__breakdown_lookahead(self, &lookahead, ERROR_STATE, &self->reusable_node);
          }

          markdown_ts_parser__recover(self, version, lookahead);
          if (did_reuse) reusable_node_advance(&self->reusable_node);
          return true;
        }
      }
    }

    // If a reduction was performed, then replace the current stack version
    // with one of the stack versions created by a reduction, and continue
    // processing this version of the stack with the same lookahead symbol.
    if (last_reduction_version != STACK_VERSION_NONE) {
      markdown_ts_stack_renumber_version(self->stack, last_reduction_version, version);
      LOG_STACK();
      state = markdown_ts_stack_state(self->stack, version);

      // At the end of a non-terminal extra rule, the lexer will return a
      // null subtree, because the parser needs to perform a fixed reduction
      // regardless of the lookahead node. After performing that reduction,
      // (and completing the non-terminal extra rule) run the lexer again based
      // on the current parse state.
      if (!lookahead.ptr) {
        needs_lex = true;
      } else {
        markdown_ts_language_table_entry(
          self->language,
          state,
          markdown_ts_subtree_leaf_symbol(lookahead),
          &table_entry
        );
      }

      continue;
    }

    // A reduction was performed, but was merged into an existing stack version.
    // This version can be discarded.
    if (did_reduce) {
      if (lookahead.ptr) {
        markdown_ts_subtree_release(&self->tree_pool, lookahead);
      }
      markdown_ts_stack_halt(self->stack, version);
      return true;
    }

    // If the current lookahead token is a keyword that is not valid, but the
    // default word token *is* valid, then treat the lookahead token as the word
    // token instead. If the lookahead is a node reused from the old tree whose
    // first leaf is such a keyword, break the node down to that leaf first.
    Subtree first_leaf = lookahead;
    while (markdown_ts_subtree_child_count(first_leaf) > 0) {
      first_leaf = markdown_ts_subtree_children(first_leaf)[0];
    }
    if (
      markdown_ts_subtree_is_keyword(first_leaf) &&
      markdown_ts_subtree_symbol(first_leaf) != self->language->keyword_capture_token &&
      !markdown_ts_language_is_reserved_word(self->language, state, markdown_ts_subtree_symbol(first_leaf))
    ) {
      markdown_ts_language_table_entry(
        self->language,
        state,
        self->language->keyword_capture_token,
        &table_entry
      );
      if (table_entry.action_count > 0) {
        if (markdown_ts_subtree_child_count(lookahead) > 0) {
          // Every node above the keyword has the parse state the keyword was shifted from, which
          // has an action for it, so it isn't `state`, and the breakdown reaches the keyword.
          markdown_ts_parser__breakdown_lookahead(self, &lookahead, state, &self->reusable_node);
          markdown_ts_assert(markdown_ts_subtree_child_count(lookahead) == 0);
        }
        LOG(
          "switch from_keyword:%s, to_word_token:%s",
          TREE_NAME(lookahead),
          SYM_NAME(self->language->keyword_capture_token)
        );

        MutableSubtree mutable_lookahead = markdown_ts_subtree_make_mut(&self->tree_pool, lookahead);
        markdown_ts_subtree_set_symbol(&mutable_lookahead, self->language->keyword_capture_token, self->language);
        lookahead = markdown_ts_subtree_from_mut(mutable_lookahead);
        continue;
      }
    }

    // If the current lookahead token is not valid and the parser is
    // already in the error state, restart the error recovery process.
    if (state == ERROR_STATE) {
      markdown_ts_parser__recover(self, version, lookahead);
      return true;
    }

    // If the current lookahead token is not valid and the previous subtree on
    // the stack was reused from an old tree, then it wasn't actually valid to
    // reuse that previous subtree. Remove it from the stack, and in its place,
    // push each of its children. Then try again to process the current lookahead.
    if (markdown_ts_parser__breakdown_top_of_stack(self, version)) {
      state = markdown_ts_stack_state(self->stack, version);
      markdown_ts_subtree_release(&self->tree_pool, lookahead);
      needs_lex = true;
      continue;
    }

    // Otherwise, there is definitely an error in this version of the parse stack.
    // Mark this version as paused and continue processing any other stack
    // versions that exist. If some other version advances successfully, then
    // this version can simply be removed. But if all versions end up paused,
    // then error recovery is needed.
    LOG("detect_error lookahead:%s", TREE_NAME(lookahead));
    markdown_ts_stack_pause(self->stack, version, lookahead);
    return true;
  }
}

static uint32_t markdown_ts_parser__condense_stack(TSParser *self) {
  bool made_changes = false;
  uint32_t min_error_cost = UINT32_MAX;
  for (StackVersion i = 0; i < markdown_ts_stack_version_count(self->stack); i++) {
    // Prune any versions that have been marked for removal.
    if (markdown_ts_stack_is_halted(self->stack, i)) {
      markdown_ts_stack_remove_version(self->stack, i);
      i--;
      continue;
    }

    // Keep track of the minimum error cost of any stack version so
    // that it can be returned.
    ErrorStatus status_i = markdown_ts_parser__version_status(self, i);
    if (!status_i.is_in_error && status_i.cost < min_error_cost) {
      min_error_cost = status_i.cost;
    }

    // Examine each pair of stack versions, removing any versions that
    // are clearly worse than another version. Ensure that the versions
    // are ordered from most promising to least promising.
    for (StackVersion j = 0; j < i; j++) {
      ErrorStatus status_j = markdown_ts_parser__version_status(self, j);

      switch (markdown_ts_parser__compare_versions(self, status_j, status_i)) {
        case ErrorComparisonTakeLeft:
          made_changes = true;
          markdown_ts_stack_remove_version(self->stack, i);
          i--;
          j = i;
          break;

        case ErrorComparisonPreferLeft:
        case ErrorComparisonNone:
          if (markdown_ts_stack_merge(self->stack, j, i)) {
            made_changes = true;
            i--;
            j = i;
          }
          break;

        case ErrorComparisonPreferRight:
          made_changes = true;
          if (markdown_ts_stack_merge(self->stack, j, i)) {
            i--;
            j = i;
          } else {
            markdown_ts_stack_swap_versions(self->stack, i, j);
          }
          break;

        case ErrorComparisonTakeRight:
          made_changes = true;
          markdown_ts_stack_remove_version(self->stack, j);
          i--;
          j--;
          break;
      }
    }
  }

  // Enforce a hard upper bound on the number of stack versions by
  // discarding the least promising versions.
  while (markdown_ts_stack_version_count(self->stack) > MAX_VERSION_COUNT) {
    markdown_ts_stack_remove_version(self->stack, MAX_VERSION_COUNT);
    made_changes = true;
  }

  // If the best-performing stack version is currently paused, or all
  // versions are paused, then resume the best paused version and begin
  // the error recovery process. Otherwise, remove the paused versions.
  if (markdown_ts_stack_version_count(self->stack) > 0) {
    bool has_unpaused_version = false;
    for (StackVersion i = 0, n = markdown_ts_stack_version_count(self->stack); i < n; i++) {
      if (markdown_ts_stack_is_paused(self->stack, i)) {
        if (!has_unpaused_version && self->accept_count < MAX_VERSION_COUNT) {
          LOG("resume version:%u", i);
          min_error_cost = markdown_ts_stack_error_cost(self->stack, i);
          Subtree lookahead = markdown_ts_stack_resume(self->stack, i);
          markdown_ts_parser__handle_error(self, i, lookahead);
          has_unpaused_version = true;
        } else {
          markdown_ts_stack_remove_version(self->stack, i);
          made_changes = true;
          i--;
          n--;
        }
      } else {
        has_unpaused_version = true;
      }
    }
  }

  if (made_changes) {
    LOG("condense");
    LOG_STACK();
  }

  return min_error_cost;
}

static bool markdown_ts_parser__balance_subtree(TSParser *self) {
  Subtree finished_tree = self->finished_tree;

  // If we haven't canceled balancing in progress before, then we want to clear the tree stack and
  // push the initial finished tree onto it. Otherwise, if we're resuming balancing after a
  // cancellation, we don't want to clear the tree stack.
  if (!self->canceled_balancing) {
    array_clear(&self->tree_pool.tree_stack);
    if (markdown_ts_subtree_child_count(finished_tree) > 0 && finished_tree.ptr->ref_count == 1) {
      array_push(&self->tree_pool.tree_stack, markdown_ts_subtree_to_mut_unsafe(finished_tree));
    }
  }

  while (self->tree_pool.tree_stack.size > 0) {
    if (!markdown_ts_parser__check_progress(self, NULL, NULL, 1)) {
      return false;
    }

    MutableSubtree tree = *array_get(&self->tree_pool.tree_stack, 
      self->tree_pool.tree_stack.size - 1
    );

    if (tree.ptr->repeat_depth > 0) {
      Subtree child1 = markdown_ts_subtree_children(tree)[0];
      Subtree child2 = markdown_ts_subtree_children(tree)[tree.ptr->child_count - 1];
      uint32_t depth1 = markdown_ts_subtree_repeat_depth(child1);
      uint32_t depth2 = markdown_ts_subtree_repeat_depth(child2);
      if (depth1 > depth2) {
        for (uint32_t i = (depth1 - depth2) / 2; i > 0; i /= 2) {
          markdown_ts_subtree_compress(tree, i, self->language, &self->tree_pool.tree_stack);

          // We scale the operation count increment in `markdown_ts_parser__check_progress` proportionately to the compression
          // size since larger values of i take longer to process. Shifting by 4 empirically provides good check
          // intervals (e.g. 193 operations when i=3100) to prevent blocking during large compressions.
          uint32_t operations = i >> 4 > 0 ? i >> 4 : 1;
          if (!markdown_ts_parser__check_progress(self, NULL, NULL, operations)) {
            return false;
          }
        }
      }
    }

    (void)array_pop(&self->tree_pool.tree_stack);

    for (uint32_t i = 0; i < tree.ptr->child_count; i++) {
      Subtree child = markdown_ts_subtree_children(tree)[i];
      if (markdown_ts_subtree_child_count(child) > 0 && child.ptr->ref_count == 1) {
        array_push(&self->tree_pool.tree_stack, markdown_ts_subtree_to_mut_unsafe(child));
      }
    }
  }

  return true;
}

static bool markdown_ts_parser_has_outstanding_parse(TSParser *self) {
  return (
    self->canceled_balancing ||
    self->external_scanner_payload ||
    markdown_ts_stack_state(self->stack, 0) != 1 ||
    markdown_ts_stack_node_count_since_error(self->stack, 0) != 0
  );
}

// Parser - Public

TSParser *markdown_ts_parser_new(void) {
  TSParser *self = markdown_ts_calloc(1, sizeof(TSParser));
  markdown_ts_lexer_init(&self->lexer);
  array_init(&self->reduce_actions);
  array_reserve(&self->reduce_actions, 4);
  self->tree_pool = markdown_ts_subtree_pool_new(32);
  self->stack = markdown_ts_stack_new(&self->tree_pool);
  self->finished_tree = NULL_SUBTREE;
  self->reusable_node = reusable_node_new();
  self->dot_graph_file = NULL;
  self->language = NULL;
  self->has_scanner_error = false;
  self->has_error = false;
  self->canceled_balancing = false;
  self->external_scanner_payload = NULL;
  self->operation_count = 0;
  self->old_tree = NULL_SUBTREE;
  self->included_range_differences = (TSRangeArray) array_new();
  self->included_range_difference_index = 0;
  markdown_ts_parser__set_cached_token(self, 0, NULL_SUBTREE, NULL_SUBTREE);
  return self;
}

void markdown_ts_parser_delete(TSParser *self) {
  if (!self) return;

  markdown_ts_parser_set_language(self, NULL);
  markdown_ts_stack_delete(self->stack);
  if (self->reduce_actions.contents) {
    array_delete(&self->reduce_actions);
  }
  if (self->included_range_differences.contents) {
    array_delete(&self->included_range_differences);
  }
  if (self->old_tree.ptr) {
    markdown_ts_subtree_release(&self->tree_pool, self->old_tree);
    self->old_tree = NULL_SUBTREE;
  }
  markdown_ts_wasm_store_delete(self->wasm_store);
  markdown_ts_lexer_delete(&self->lexer);
  markdown_ts_parser__set_cached_token(self, 0, NULL_SUBTREE, NULL_SUBTREE);
  markdown_ts_subtree_pool_delete(&self->tree_pool);
  reusable_node_delete(&self->reusable_node);
  array_delete(&self->trailing_extras);
  array_delete(&self->trailing_extras2);
  array_delete(&self->scratch_trees);
  markdown_ts_free(self);
}

const TSLanguage *markdown_ts_parser_language(const TSParser *self) {
  return self->language;
}

bool markdown_ts_parser_set_language(TSParser *self, const TSLanguage *language) {
  markdown_ts_parser_reset(self);
  markdown_ts_language_delete(self->language);
  self->language = NULL;

  if (language) {
    if (
      language->abi_version > TREE_SITTER_LANGUAGE_VERSION ||
      language->abi_version < TREE_SITTER_MIN_COMPATIBLE_LANGUAGE_VERSION
    ) return false;

    if (!markdown_ts_language_is_parseable(language)) return false;

    if (markdown_ts_language_is_wasm(language)) {
      if (
        !self->wasm_store ||
        !markdown_ts_wasm_store_start(self->wasm_store, &self->lexer.data, language)
      ) return false;
    }
  }

  self->language = markdown_ts_language_copy(language);
  return true;
}

TSLogger markdown_ts_parser_logger(const TSParser *self) {
  return self->lexer.logger;
}

void markdown_ts_parser_set_logger(TSParser *self, TSLogger logger) {
  self->lexer.logger = logger;
}

void markdown_ts_parser_print_dot_graphs(TSParser *self, int fd) {
  if (self->dot_graph_file) {
    fclose(self->dot_graph_file);
  }

  if (fd >= 0) {
    #ifdef _WIN32
    self->dot_graph_file = _fdopen(fd, "a");
    #else
    self->dot_graph_file = fdopen(fd, "a");
    #endif
  } else {
    self->dot_graph_file = NULL;
  }
}

bool markdown_ts_parser_set_included_ranges(
  TSParser *self,
  const TSRange *ranges,
  uint32_t count
) {
  return markdown_ts_lexer_set_included_ranges(&self->lexer, ranges, count);
}

const TSRange *markdown_ts_parser_included_ranges(const TSParser *self, uint32_t *count) {
  return markdown_ts_lexer_included_ranges(&self->lexer, count);
}

void markdown_ts_parser_reset(TSParser *self) {
  markdown_ts_parser__external_scanner_destroy(self);
  if (self->wasm_store) {
    markdown_ts_wasm_store_reset(self->wasm_store);
  }

  if (self->old_tree.ptr) {
    markdown_ts_subtree_release(&self->tree_pool, self->old_tree);
    self->old_tree = NULL_SUBTREE;
  }

  reusable_node_clear(&self->reusable_node);
  markdown_ts_lexer_reset(&self->lexer, length_zero());
  markdown_ts_stack_clear(self->stack);
  markdown_ts_parser__set_cached_token(self, 0, NULL_SUBTREE, NULL_SUBTREE);
  if (self->finished_tree.ptr) {
    markdown_ts_subtree_release(&self->tree_pool, self->finished_tree);
    self->finished_tree = NULL_SUBTREE;
  }
  self->accept_count = 0;
  self->has_scanner_error = false;
  self->has_error = false;
  self->canceled_balancing = false;
  self->parse_options = (TSParseOptions) {0};
  self->parse_state = (TSParseState) {0};
}

TSTree *markdown_ts_parser_parse(
  TSParser *self,
  const TSTree *old_tree,
  TSInput input
) {
  TSTree *result = NULL;
  if (
    !self->language || !input.read ||
    (old_tree && old_tree->language != self->language)
  ) return NULL;

  if (markdown_ts_language_is_wasm(self->language)) {
    if (!self->wasm_store) return NULL;
    markdown_ts_wasm_store_start(self->wasm_store, &self->lexer.data, self->language);
  }

  markdown_ts_lexer_set_input(&self->lexer, input);
  array_clear(&self->included_range_differences);
  self->included_range_difference_index = 0;

  self->operation_count = 0;

  if (markdown_ts_parser_has_outstanding_parse(self)) {
    LOG("resume_parsing");
    if (self->canceled_balancing) goto balance;
  } else {
    markdown_ts_parser__external_scanner_create(self);
    if (self->has_scanner_error) goto exit;

    if (old_tree) {
      markdown_ts_subtree_retain(old_tree->root);
      self->old_tree = old_tree->root;
      markdown_ts_range_array_get_changed_ranges(
        old_tree->included_ranges, old_tree->included_range_count,
        self->lexer.included_ranges, self->lexer.included_range_count,
        &self->included_range_differences
      );
      reusable_node_reset(&self->reusable_node, old_tree->root);
      LOG("parse_after_edit");
      LOG_TREE(self->old_tree);
      for (uint32_t i = 0; i < self->included_range_differences.size; i++) {
        TSRange *range = array_get(&self->included_range_differences, i);
        LOG("different_included_range %u - %u", range->start_byte, range->end_byte);
      }
    } else {
      reusable_node_clear(&self->reusable_node);
      LOG("new_parse");
    }
  }

  uint32_t position = 0, last_position = 0, version_count = 0;
  do {
    for (
      StackVersion version = 0;
      version_count = markdown_ts_stack_version_count(self->stack),
      version < version_count;
      version++
    ) {
      bool allow_node_reuse = version_count == 1;
      while (markdown_ts_stack_is_active(self->stack, version)) {
        LOG(
          "process version:%u, version_count:%u, state:%d, row:%u, col:%u",
          version,
          markdown_ts_stack_version_count(self->stack),
          markdown_ts_stack_state(self->stack, version),
          markdown_ts_stack_position(self->stack, version).extent.row,
          markdown_ts_stack_position(self->stack, version).extent.column
        );

        uint32_t position_before_advance = markdown_ts_stack_position(self->stack, version).bytes;
        if (!markdown_ts_parser__advance(self, version, allow_node_reuse)) {
          if (self->has_scanner_error) goto exit;
          return NULL;
        }

        LOG_STACK();

        // Stop processing this version once it's past `last_position`, the furthest position any
        // version has reached, or, for versions after the first, once this advance moved it to
        // `last_position`. Shifting a zero-width token there doesn't move it, so it keeps going to
        // the next token, as the first version does. Otherwise the stack could be condensed first,
        // and the nodes this version then reduces on that token wouldn't be marked fragile.
        position = markdown_ts_stack_position(self->stack, version).bytes;
        if (
          position > last_position ||
          (version > 0 && position == last_position && position > position_before_advance)
        ) {
          last_position = position;
          break;
        }
      }
    }

    // After advancing each version of the stack, re-sort the versions by their cost,
    // removing any versions that are no longer worth pursuing.
    uint32_t min_error_cost = markdown_ts_parser__condense_stack(self);

    // If there's already a finished parse tree that's better than any in-progress version,
    // then terminate parsing. Clear the parse stack to remove any extra references to subtrees
    // within the finished tree, ensuring that these subtrees can be safely mutated in-place
    // for rebalancing.
    if (self->finished_tree.ptr && markdown_ts_subtree_error_cost(self->finished_tree) < min_error_cost) {
      markdown_ts_stack_clear(self->stack);
      break;
    }

    while (self->included_range_difference_index < self->included_range_differences.size) {
      TSRange *range = array_get(&self->included_range_differences, self->included_range_difference_index);
      if (range->end_byte <= position) {
        self->included_range_difference_index++;
      } else {
        break;
      }
    }
  } while (version_count != 0);

balance:
  markdown_ts_assert(self->finished_tree.ptr);
  if (!markdown_ts_parser__balance_subtree(self)) {
    self->canceled_balancing = true;
    return NULL;
  }
  self->canceled_balancing = false;
  LOG("done");
  LOG_TREE(self->finished_tree);

  result = markdown_ts_tree_new(
    self->finished_tree,
    self->language,
    self->lexer.included_ranges,
    self->lexer.included_range_count
  );
  self->finished_tree = NULL_SUBTREE;

exit:
  markdown_ts_parser_reset(self);
  return result;
}

TSTree *markdown_ts_parser_parse_with_options(
  TSParser *self,
  const TSTree *old_tree,
  TSInput input,
  TSParseOptions parse_options
) {
  self->parse_options = parse_options;
  self->parse_state.payload = parse_options.payload;
  TSTree *result = markdown_ts_parser_parse(self, old_tree, input);
  // Reset parser options before further parse calls.
  self->parse_options = (TSParseOptions) {0};
  return result;
}

TSTree *markdown_ts_parser_parse_string(
  TSParser *self,
  const TSTree *old_tree,
  const char *string,
  uint32_t length
) {
  return markdown_ts_parser_parse_string_encoding(self, old_tree, string, length, TSInputEncodingUTF8);
}

TSTree *markdown_ts_parser_parse_string_encoding(
  TSParser *self,
  const TSTree *old_tree,
  const char *string,
  uint32_t length,
  TSInputEncoding encoding
) {
  TSStringInput input = {string, length};
  return markdown_ts_parser_parse(self, old_tree, (TSInput) {
    &input,
    markdown_ts_string_input_read,
    encoding,
    NULL,
  });
}

void markdown_ts_parser_set_wasm_store(TSParser *self, TSWasmStore *store) {
  if (self->language && markdown_ts_language_is_wasm(self->language)) {
    // Copy the assigned language into the new store.
    const TSLanguage *copy = markdown_ts_language_copy(self->language);
    markdown_ts_parser_set_language(self, copy);
    markdown_ts_language_delete(copy);
  }

  markdown_ts_wasm_store_delete(self->wasm_store);
  self->wasm_store = store;
}

TSWasmStore *markdown_ts_parser_take_wasm_store(TSParser *self) {
  if (self->language && markdown_ts_language_is_wasm(self->language)) {
    markdown_ts_parser_set_language(self, NULL);
  }

  TSWasmStore *result = self->wasm_store;
  self->wasm_store = NULL;
  return result;
}

#undef LOG
