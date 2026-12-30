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

## F334 · Scoped attributes

`read_dot_attributes[width](text)` consumes one or more adjacent
bracket groups, allowing empty groups. Each entry is an identifier,
equals and an identifier. A comma or semicolon may follow an entry.
For duplicate keys the last value wins, even across groups. Unquoted
keywords cannot be keys or values. Empty text, trailing input and
missing keys or values raise with a byte offset. The returned
`Dict[String, String]` owns all names and values. With ordinary
hashing expect O(1+n) time and space for n bytes, including lexing.
Adversarial collisions can cause quadratic work.

`DOTDefaults()` starts at depth zero with three empty maps for
`DOTScope.graph`, `.node` and `.edge`. Use `set(scope, key, value)`
to copy any key and value including empty strings. `apply(scope, map)`
copies all entries, doing nothing on empty input. `attributes(scope)`
returns an independent snapshot. Changes affect only future snapshots.
An `enter()` inherits all current settings. `leave()` restores them,
raising `DOTError.no_parent` without changes at the root.

Each nested edit records its overwritten value or absence. An entry
mark gives the first change in that scope. Undoing edits backward to
that mark restores precisely the parent, including repeated assignments
and shadowed empty values. Depth lookup costs O(1), entry amortized
O(1). Under ordinary hashing expect amortized O(1) per change plus
key and value bytes copied, including saved values. Leaving costs
one such operation per reverted change plus O(1). Applying a map
adds the cost of scanning its capacity. Snapshots take time and space
linear in retained map capacity plus copied text. Memory holds the
three maps, active history and marks plus retained container capacity.
There is no full schema copy on scope entry.
