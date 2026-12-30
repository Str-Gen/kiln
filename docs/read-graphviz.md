# Reading Graphviz DOT

The [writer](graphviz.md) uses decimal vertex names and preserves
parallel arcs. The reader also accepts symbolic identifiers. See
[reference scope](references.md#graphviz-input) and the
[DOT language](https://graphviz.org/doc/info/lang.html).

## F333 · Tokens and identifiers

`DOTLexer(text)` borrows UTF-8 in O(1). Keep its storage stationary
until all lexer copies expire. Each copy advances independently.
`next[width]()` returns an owned `DOTToken` with kind, normalized
value and half-open byte bounds. Blank input and exhaustion return
a repeatable `end` token with both offsets at the input length.
`DOTError` reports byte offsets and leaves the cursor unchanged.

Unquoted names begin with a letter, underscore or non-ASCII byte
and can also contain digits. Six ASCII keywords ignore case.
Numerals allow a minus and one decimal point, require at least one
digit and retain their spelling. Quoted IDs always remain identifiers,
even for keywords. Remove escaped quotes and backslash-LF continuations,
keep other escapes literal and join quoted parts separated by a plus.
This is the DOT lexical value. Label-specific layout escapes such as
backslash-n remain for the application. Skip ASCII whitespace,
line comments introduced by two slashes or a hash, and non-nesting
block comments. Reject unsupported punctuation, including HTML IDs.

The scan advances by a whole token or raises. Quoted scans test
unaligned groups of 1, 2, 4, 8, 16, 32 or 64 bytes, consuming markers
in order. Width one is the scalar default. ASCII markers split only
at UTF-8 boundaries. The work per successful call is linear in bytes
examined plus one, including trivia after quoted strings to detect
concatenation. A full pass is O(1+n) time for n bytes, since any
such trailing trivia is scanned at most twice. Scratch uses O(width)
plus the owned result. An error may scan the remaining input.
