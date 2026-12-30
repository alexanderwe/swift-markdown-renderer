#ifndef TREE_SITTER_ALLOC_H_
#define TREE_SITTER_ALLOC_H_

#ifdef __cplusplus
extern "C" {
#endif

#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>

#if !defined(TREE_SITTER_HIDE_SYMBOLS) && (defined(__GNUC__) || defined(__clang__))
#define TS_PUBLIC __attribute__((visibility("default")))
#else
#define TS_PUBLIC
#endif

TS_PUBLIC extern void *(*markdown_ts_current_malloc)(size_t size);
TS_PUBLIC extern void *(*markdown_ts_current_calloc)(size_t count, size_t size);
TS_PUBLIC extern void *(*markdown_ts_current_realloc)(void *ptr, size_t size);
TS_PUBLIC extern void (*markdown_ts_current_free)(void *ptr);

// Allow clients to override allocation functions
#ifndef markdown_ts_malloc
#define markdown_ts_malloc  markdown_ts_current_malloc
#endif
#ifndef markdown_ts_calloc
#define markdown_ts_calloc  markdown_ts_current_calloc
#endif
#ifndef markdown_ts_realloc
#define markdown_ts_realloc markdown_ts_current_realloc
#endif
#ifndef markdown_ts_free
#define markdown_ts_free    markdown_ts_current_free
#endif

#ifdef __cplusplus
}
#endif

#endif // TREE_SITTER_ALLOC_H_
