# Byte parsers

Use [`parse_prefix(p, data, start=0)`](../examples/byte_parser.mojo)
to recognize a token and `parse_all` to require the selected token
to reach the end. Pass an immutable byte span or a `StringSpan`.
All positions count bytes from the beginning of that input. Embedded
zero bytes are ordinary data and positions can be inside a UTF-8
character. No whitespace is skipped.

For typed values, see [parser attributes](parse-attributes.md).
Capture ranges, decode records and combine them in tuples,
optionals and lists using the same byte positions.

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
there are matched bytes, subject to its maximum. The recognition
rules listed above allocate no match storage. Stack use follows
grammar depth. Attributed children can allocate for their values.

`ByteLiteral[width]` and `byte_repeat[width]` accept 1, 8, 16, 32
or 64. Width 1 selects scalar scans. The default derives from the
target, capped at 64. Repetition specializes a single range or set.
Other child parsers run in order, including their error checks.

## Searching and editing

[`parse_search(p, data, start=0)`](../examples/parse_search.mojo)
returns the first matching `ByteRange` or `None`. A range uses
half-open `start` and `stop` offsets. An empty match at the end
is distinct from `None`. `parse_matches` returns all disjoint
matches in order. Search resumes at the end of a nonempty match
and one byte after an empty match. An empty match at the end
stops the scan. Thus an empty literal matches n+1 positions
on n bytes. An empty match can immediately follow a nonempty
one. The normal start bounds apply.

[`parse_split(separator, data)`](../examples/parse_split.mojo)
returns owned ranges for the fields between separators. An empty
input gives zero fields. Nonempty input gives one more field than
there are separators, including empty leading, adjacent and
trailing fields. An empty literal splits `ab` into empty, `a`,
`b` and empty. The ranges outlive the input, but their meaning
depends on its original contents.

[`parse_replace(p, data, replacement)`](../examples/parse_replace.mojo)
writes the same fixed bytes at every selected match. Input and
replacement may overlap. [`parse_transform(p, data, transform)`](../examples/parse_transform.mojo)
calls `transform(hit)` with each matched range, accepting a fresh
`List[UInt8]` each time. Capture the input for read access inside
the callback. Both operations return independent byte lists.
UTF-8 input can yield non-UTF-8 output. The scan always concerns
the original bytes, so inserted data never matches again.

Supply `first_only=True` for one replacement or `limit=n` to
cap the output length. A negative limit raises `invalid_limit`
before searching. Each unchanged prefix must fit before the
corresponding callback runs. Every inserted piece and the final
suffix must also fit. Excess raises `too_large`. Any error discards
partial output. Earlier callback effects are still visible. The
limit does not restrict allocation inside the callback.

General search attempts at most one prefix per position. Sum
the costs of those attempts, which can revisit long suffixes.
A repeated range or set is scanned in linear time. Match and
field collection add amortized linear work and space in the
number of ranges. Rewriting adds amortized linear work and
space in output bytes plus callback costs and one temporary
replacement at a time. The scan itself uses constant extra
storage beyond the grammar calls and result.

[Search and replacement review](f-series/review-wave33.md) ·
[Boost.Parser views](references.md#boostparser-range-operations)

[Review and measurements](f-series/review-wave32.md) ·
[Boost.Parser](references.md#boostparser-recognition)
