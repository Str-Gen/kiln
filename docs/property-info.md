# INFO property trees

The [property tree](property-tree.md) preserves order, repeated names and
values on internal nodes. The INFO dialect here is for in-memory UTF-8.
It uses Boost.PropertyTree's stream grammar with explicit error offsets.
See the [comparison protocol](references.md#boostpropertytree-info).
The pinned standard library supplies StringSpan and byte slicing. Its
split and splitlines can check simple cases but lack INFO quote, comment
and nesting rules.

## F273 · Borrowed tokens

Construct an `INFOLexer` over a StringSpan. Each call to
`next[width]()` returns an optional `INFOToken`. End of input,
including an empty or comment-only document, gives None repeatedly.
The cursor advances only on success. A copy takes O(1) space and
advances independently. The cursor and every raw span borrow the source,
which must outlive them without mutation. Discarding the cursor leaves
a token usable. No pointers to cursor state escape.

Tokens have a kind (word, quoted, opening or closing), one-based
physical line, zero-based half-open byte range start..end including
any quotes, and raw content excluding the surrounding quotes. Braces
are individual tokens only at token start. Unquoted words run to ASCII
whitespace, semicolon or end. A semicolon outside quotes comments through
the end of the line. LF starts a new line. CR is whitespace outside
quotes. A backslash inside quotes protects the next byte for delimiter
recognition. A backslash after a quoted token plus optional horizontal
whitespace must end the line apart from whitespace or a comment.
The continuation field gives its byte index, otherwise −1.

An INFOError identifies the first observed invalid byte. A raw NUL,
including in a comment, is invalid. A line-leading hash after optional
whitespace denotes an unsupported directive. The lexer never opens a
file. Quote that key to treat it as data. A missing closing quote reports
the LF or input length. A bad continuation suffix reports its first
non-space byte. Decoding escapes and checking grammar are separate.

A full scan costs O(1+b) for b bytes for a fixed lane width. Each pull
costs O(1+bytes inspected) with O(width) scratch and no allocation.
Allowed widths are powers of two from 1 through 64. Width one is the
scalar baseline. Group searches use whole unaligned byte loads within
the remaining span and handle short inputs in scalar code. Slices cut
at ASCII boundaries, even when a group ends inside a UTF-8 code point.

## F274 · Read a nested document

`read_property_info[width](source)` borrows input only during the call.
The returned PropertyTree owns an unnamed root and all keys and values.
An empty document gives just the root. All nodes have automatic kind.
Keys are literal, including dots, empty quoted names and duplicates.
The root holds the ordered top-level entries. An entry can hold both
data and children. A bare key and an empty quoted value both give
empty data.

A word or quoted string begins an entry. The next such token on that
line supplies its value. More pairs can follow. An opening brace attaches
to the most recent sibling, before or after its value, even across blank
lines. Closing a group clears that attachment. Only quoted data can
continue. Join it with the next quoted fragment on a later nonempty,
noncomment line. The final fragment may be followed by more pairs.
A missing fragment is an error even at EOF. Escapes work in both bare
and quoted text. The reader rejects unknown escapes at the backslash.

Check nonnegative max_bytes, max_nodes and max_depth first, then the
input byte bound. Defaults are 1,048,576 bytes, 65,536 nonroot nodes
and depth 256 with the root at depth zero. Input overflow reports
the byte limit. Check each key's depth then the node limit, reporting
the key's opening byte. A mismatched brace reports its byte. Missing
closing braces or missing final fragments report input length. No
partial tree escapes. The filename syntax of Boost is unavailable.

The active parent is the open group's node index. Each child records
that index, so one parent lookup closes the group. The last sibling
is reset at either brace and is the only eligible target for another
open or data fragment. Neither recursion nor an extra stack is needed.
For b input bytes use O(1+b) expected time and result space, O(1+b²)
time with adversarial hashing in wide sibling indices. Temporary storage
includes the current decoded field and tree growth. A continuation
appends to the same growing buffer in amortized linear total work.
