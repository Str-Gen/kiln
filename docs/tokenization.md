# Byte tokenization

Choose by the information that determines the next boundary.
Every position counts bytes starting at zero in the supplied span.
An embedded NUL has no special meaning. A byte boundary can fall
inside a UTF-8 character. The string examples use separators that
preserve character boundaries.

| Operation | Input that defines boundaries | What a caller receives |
|---|---|---|
| [`literal_matches` and `split_literal`](../examples/literal_search.mojo) | A reusable literal | Matches or the gaps between them |
| [`char_tokens`](../examples/char_tokens.mojo) | Two byte sets or a lane classifier | Gaps and selected one-byte separators |
| [`offset_tokens`](../examples/offset_tokens.mojo) | Field lengths | Consecutive fields |
| [`trim_runs` and `trim_fill`](../examples/trim_runs.mojo) | A predicate over bytes | An owned byte list |

The first three rows produce single-pass iterators. Call `next`,
break early or transfer the iterator to a loop. Each result is a
[`ByteRange`](byte-splitting.md) holding its own `start` and
exclusive `stop`. It remains meaningful after iteration if applied
to the same byte sequence. No iterator copies the input or allocates
storage for the results. Repeated pulls after exhaustion raise
`StopIteration`. Bounds refer to the unconsumed suffix. The upper
bound is absent when a convenient bound would exceed `Int.max` or a
wrapping schedule might emit arbitrarily many empty fields per byte.

Keep borrowed inputs unchanged until the last use of the iterator.
Some implementations cache comparisons on later bytes. The iterator
over field lengths retains only the schedule. It snapshots the input
length at construction. The returned offsets always refer to the
original data, even if the caller has since discarded it.

All widths default to one. The byte operations support 1, 8, 16, 32
and 64. Field lengths use Int lanes of width 1, 2, 4 or 8. Full
groups may start at any element. No operation needs padding.

## A compiled literal

Run `pixi run example-literal-search`. Construct a
[`BoyerMoorePattern`](byte-search.md) once in O(m+256) work and
space for m pattern bytes. Pass the same pattern to both operations.
They borrow the data and the compiled pattern, including its
owned bytes. Replacing the pattern invalidates that borrow.

For `"aaaaa"` with literal `"aa"`, matches are [0,2) and [2,4).
Splitting yields [0,0), [2,2) and [4,5). An empty pattern never
matches. In that case the split returns the entire input once.
On empty input there are no matches and exactly one empty split
field for every pattern.

The next possible start is the end of the last match. One-byte
literals check the current byte first and use the same
[group search](sequence-queries.md) as the sequence queries for
the remaining positions. Short multi-byte patterns reuse the
Boyer–Moore mask cursor. The lowest pending start at or beyond
the minimum is next in left-to-right order. Longer literals use
the bounded-work Boyer–Moore lookup. Its comparison credit and
linear fallback bound the work by the traversed length plus the
pattern length per successful search. Each success consumes the
whole match. The last unsuccessful search runs at most once.
Consequently setup and state are O(1), one pull can scan the
entire suffix, and a complete traversal takes O(n+1) after
preprocessing. See [the literal tests](../tests/test_literal_search.mojo)
for a direct scan and pinned `StringSpan.find` and `split` checks
on shared semantics.

## Retained and dropped separators

Run `pixi run example-char-tokens`. `ByteSeparators(dropped,kept)`
owns two [byte sets](streaming.md#c60--reusable-byte-membership).
Construction takes O(1+len(dropped)+len(kept)) time and constant
space. Either list may be empty or include repeated bytes.
`char_tokens[width, keep_empty=False](data, policy^)` consumes a
policy. Pass `policy.copy()` for reuse when supported. A custom
`SeparatorPolicy` must classify each byte independently at constant
cost and give the same answer at every width, including one. Return
two Boolean masks from `classify[width]`, dropped first and kept
second. A kept byte wins a tie.

For `" x++,y "`, drop space and comma and keep plus. Without empty
gaps the tokens are `"x"`, `"+"`, `"+"` and `"y"`. With empty gaps
the sequence is `""`, `"x"`, `"+"`, `""`, `"+"`, `""`, `"y"` and
`""`. Empty input yields no tokens in either mode.

A mask marks all remaining separator positions in the loaded
group. A second mask identifies the kept ones. Clear the lowest
bit after each boundary. If a gap and a kept separator are both
due, emit the gap first and remember the pending byte. A complete
block of dropped bytes can be skipped when empty gaps are disabled
and no preceding field is pending. The scalar tail uses the same
state. No lookahead past the group is needed. With constant policy
cost, setup and state take O(1) besides the policy, one pull can
take O(n+1) and a full traversal takes O(n+1). There are at most
2n+1 outputs. The [tests](../tests/test_char_tokens.mojo) enumerate
all three-class strings through length eight, check mask seams,
compare every byte value and use `StringSpan.split` for a shared
single-separator case.

## Fields by length

Run `pixi run example-offset-tokens`. Use
`offset_tokens[width, wrap=True, partial=True](data,lengths)`.
Validation precedes any output, even for empty data. An empty
schedule raises `OffsetError.empty()`. A negative length raises
`OffsetError.negative(i)` at its first index. A repeating schedule
with no positive length raises `OffsetError.no_progress()`.
One pass through a nonempty all-zero schedule is valid.

Each pull either consumes one specified length, stops, or returns
the final short field. Comparing against the remaining length
before addition prevents overflow even at `Int.max`. Zero lengths
produce empty fields only while input remains. No field follows
the end of the input. With lengths [2,0,3] and four input bytes,
the first two ranges are [0,2) and [2,2). Partial mode adds
[2,4). Strict mode stops after [2,2).

With m lengths the iterator uses O(m+1) setup work, O(1) state
and O(1) per pull. A wrapping schedule advances by at least one
byte in a full cycle, so even schedules with zeros terminate.
See the [model and error tests](../tests/test_offset_tokens.mojo)
and the [one-byte-short comparison](f-series/review-wave13.md).

## Compress or replace runs

Run `pixi run example-trim-runs`. Both operations accept a
[`BytePredicate`](../src/datastructures/ascii_trim.mojo) as the
second compile-time argument after width. The default matches
the six ASCII whitespace bytes. Both trim matching runs at the
edges and return an empty list for empty or all-matching input.

`trim_runs` keeps the first byte of each remaining run. Thus
`"a\t b"` becomes `"a\tb"`. `trim_fill` replaces each internal
run once with the supplied bytes. An empty fill removes all such
runs. The fill may alias the input and both borrows end at return.
Neither input changes. The result owns its bytes.

The first pass across the trimmed interior counts clear lanes and
run starts. The predecessor of lane zero is the last bit of the
previous group. AND with the complemented predecessor mask selects
starts. XOR with that same predecessor mask identifies successive
entry and exit positions for the writing pass. Because both edges
are clear, transitions alternate and the final suffix needs no
replacement. Use the [checked replacement size](byte-search.md)
to reject `TextError.size_overflow` before allocating. For z output
bytes the cost is O(n+z+1) work and O(1) scratch besides the output.
For `trim_runs`, z ≤ n. The [tests](../tests/test_trim_runs.mojo)
exercise custom predicates, overlapping spans and long runs.
The pinned string comparisons use ASCII whitespace where the
definitions agree.

The traversal arguments use loop invariants and aggregate analysis
as in CLRS, fourth edition, chapters 2 and 16. Chapter 32 supplies
the literal matching foundation. See the [review](f-series/review-wave13.md)
for reference procedures, measured tradeoffs and verification.
