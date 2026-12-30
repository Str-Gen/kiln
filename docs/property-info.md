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
