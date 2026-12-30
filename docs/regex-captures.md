# Byte regex captures

These operations use [ByteRegex](byte-regex.md) with its existing
byte grammar. They own offsets and retain no input borrows. Offsets
are half-open byte ranges, including on UTF-8 input.

## F229 · Capture numbers

[Example](../examples/regex_groups.mojo) · [Tests](../tests/test_regex_groups.mojo)

`group_count()` counts parenthesized subexpressions, excluding the
whole match. Number them from one in opening-parenthesis order.
`group_info(k)` returns a detached `RegexGroup` with `pattern` spanning
both parentheses and their contents, excluding any following quantifier.
`parent` is the enclosing number, zero at the top level. Zero and all
other invalid requests raise `RegexError.invalid_capture(k)`. A pattern
without groups, including the empty pattern, has count zero.

The parser opens a numbered record when pushing a frame, then records
its end before returning to the enclosing frame. Classes and escapes
consume their own syntax, so literal parentheses there never create
groups. The iterative stack handles deep nesting. Each entry is
opened and closed once, so compiling m bytes still takes O(m+1)
time and space. Both queries take O(1) time and space. The g
records take O(g+1) persistent space even if literal search can
discard the compiled automata.

## F230 · Captured spans

[Example](../examples/regex_capture.mojo) · [Tests](../tests/test_regex_capture.mojo)

`capture_full(data)` accepts a byte span or string span. Return an
owned `RegexMatch` only if the pattern matches the complete input,
including an empty input for nullable patterns. Its `whole()` and
`group(0)` name that range. `group_count()` excludes zero. For
1 ≤ k ≤ g, `group(k)` returns a present range for a participating
group, including a zero-length match. It returns None for a group
never visited. A negative or larger index raises
`RegexError.invalid_capture(k)`. Access is O(1). Copying the
independent result takes O(g+1) time and space.

For a fixed whole span, consider alternatives in written order and
try the body of a quantifier before exiting it. Select the first
successful path with these priorities. A repeated capture retains
its last participating iteration. A nested group skipped on a later
iteration retains its previous value. At a single byte boundary a
path cannot revisit an instruction. A star has separate entry and
loop decisions, allowing one initial empty iteration but preventing
another empty iteration from overwriting a consuming capture. For
example, `(a|aa)(a?)` on `aa` gives one byte to each group, and
`(a*)*` on `aaa` keeps the three-byte capture.

The forward Thompson program records open and close tags. At each
position ordered threads traverse zero-byte transitions depth first.
A branch saves a rollback point for tag updates. Restore it before
the alternate branch. Earlier arrival at an instruction dominates
all later arrivals there because tag values never affect future
transitions. Only consuming transitions need to carry a snapshot
to the next position. Two reusable banks hold the current and next
threads. For s instructions, g groups and peak w consuming paths
at one position, a length-n match takes O((n+1)(s+1+gw)) time and
O(s+1+gw) auxiliary space. Here w ≤ s. The stack and rollback logs
are bounded by s. There is no recursive backtracking.

## F231 · Optional groups in searches

[Example](../examples/regex_optional.mojo) · [Tests](../tests/test_regex_optional.mojo)

`capture_first(data, start=0)` returns a single optional match.
`capture_all(data, start=0)` returns an owned list of disjoint matches.
Both accept byte spans and string spans. They select exactly the same
outer ranges as [find_first and find_all](byte-regex.md#searching-and-replacing).
Use absolute offsets even when starting later. An invalid start or
unsuccessful search returns None or an empty list. A nullable pattern
can produce one empty match on empty input.

Only after choosing the leftmost-longest outer span does the engine
resolve its subexpressions. It applies the original absolute anchors
and the F230 priority rule within those boundaries. A group never
entered has no span. An entered group consuming zero bytes has a
present span with equal endpoints. Reset participation between hits.
A group that participated in one hit cannot leak into the next.

For n input bytes use the F230 bounds plus the ordinary search cost.
The disjoint intervals consume at most n bytes in total and there
are at most n+1 results. For h hits, all-match extraction adds
O(h(g+1)) result storage and O(n+1) scratch for the search. It reuses
the capture banks across hits.
