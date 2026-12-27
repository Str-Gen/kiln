# Byte parsers

Use [`parse_prefix(p, data, start=0)`](../examples/byte_parser.mojo)
to recognize a token and `parse_all` to require the selected token
to reach the end. Pass an immutable byte span or a `StringSpan`.
All positions count bytes from the beginning of that input. Embedded
zero bytes are ordinary data and positions can be inside a UTF-8
character. No whitespace is skipped.

A `ByteParse` converts to true on success and its `offset` is the
first byte after the match. On failure, `offset` locates the unmet
requirement and `expected` gives the `ParseExpectation` category.
If a prefix succeeded but left bytes for `parse_all`, the category
is `end_of_input`. Either result may point one past the last byte.
No result holds an input reference.

[`parse_next(cursor, p, data)`](../examples/parse_sequence.mojo)
also updates the caller's `Int` cursor on success. A mismatch or
error leaves it unchanged. An empty success never advances it.
In a loop require progress before calling again.

## Compose a grammar

| Rule | Match |
|---|---|
| `ByteLiteral(text)` | A copied byte sequence, possibly empty |
| `ByteBetween(lo, hi)` | A single byte in the closed interval |
| `ByteClass(members)` | A single member of the supplied set of bytes |
| [`byte_then(a, b)`](../examples/parse_sequence.mojo) | Both in order, committing only the complete sequence |
| [`byte_first(a, b)`](../examples/parse_choice.mojo) | First success, trying b at the same start if a fails |
| [`byte_repeat(p, minimum=0, maximum=Int.max)`](../examples/parse_repeat.mojo) | A greedy run within the inclusive limits |

These factories own their child parsers. Move named rules into them
with `^`. No choice or repetition gives back consumed bytes when a
later rule fails. For example, listing `<` before `<=` selects a
single byte on the input `<=`. An outer full match then fails at
byte 1. When both alternatives fail, the farther failure wins,
with ties going to the left. If a repeat fails before the minimum,
it reports the failed child's diagnostic. After the minimum, that
failure ends the run at its last successful boundary.

## Errors and extension

`ByteParserError` distinguishes `invalid_start` for a position
outside 0 through the input length, `invalid_range` for reversed
byte bounds, `invalid_count` for negative or reversed repeat bounds,
and `no_progress` when a repeated child succeeds without consuming
a byte. A zero maximum makes no attempt. Errors propagate through
choices and repeats.

A custom `ByteParser` implements `step(data, start)` for a valid
starting position. Return `ByteParse(end)` on success or
`ByteParse(position, ParseExpectation.custom)` on ordinary failure.
Every result, including that of a nested rule, must be between
the given start and the end. The public entry points reject other
positions with `invalid_result`. The parser owns no input through
this call. A rollback restores the cursor only. Keep custom rules
free of side effects when alternatives may be tried.

## Costs

Copying a literal takes linear space and time. A set takes fixed
space and linear build time. Matching a set or range takes constant
time. Literal matching takes O(1 + matching prefix length) time.
Composition costs the sum over attempted rules. Alternatives can
read the same input. A repeat makes at most one more attempt than
there are matched bytes, subject to its maximum. The built-in
rules allocate no match storage. Stack use follows grammar depth.

`ByteLiteral[width]` and `byte_repeat[width]` accept 1, 8, 16, 32
or 64. Width 1 selects scalar scans. The default derives from the
target, capped at 64. Repetition specializes a single range or set.
Other child parsers run in order, including their error checks.

[Review and measurements](f-series/review-wave32.md) ·
[Boost.Parser](references.md#boostparser-recognition)
