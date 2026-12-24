# Borrowed ASCII trimming

[Example](../examples/ascii_trim.mojo) · [Code](../src/datastructures/ascii_trim.mojo) ·
[Tests](../tests/test_ascii_trim.mojo) · [Benchmark](../benchmarks/ascii_trim.mojo)

`trim_ascii(input)` returns the interior after dropping both outside runs.
`trim_ascii_left` drops the leading run and `trim_ascii_right` drops the
trailing run. All three default to exactly six byte values, 9 through
13 and 32. NUL, non-ASCII bytes and interior whitespace remain intact.
Empty or entirely matching input yields an empty view.

Supply a byte span. The output borrows the same storage and preserves
the origin and mutability of the input. The call never writes. Mutating
a returned mutable span updates the corresponding original bytes.
Follow the original owner's lifetime and invalidation rules. Finish with
the view before resizing, replacing or destroying its backing storage.

For example, `trim_ascii[32](field.as_bytes())` selects 32-byte blocks.
The default `ASCIIWhitespace` implements `BytePredicate`. Supply a custom
predicate as the second compile-time parameter to drop another set of
bytes. Its static `matches[width](c)` must return one boolean per lane,
independent of the other lanes, with the same result at width one and
every chosen width. It must be pure and constant work at fixed width.
The [test policy](../tests/test_ascii_trim.mojo) matches 0, 46 and 255.

## Work and invariants

Width one is scalar. Other supported widths are 8, 16, 32 and 64.
Before each block the count equals the length of the matching edge
already consumed. A matching block extends that count by its width.
At the first nonmatch, the relevant boundary is the closest nonmatching
lane to that edge. On little-endian CPUs a packed mask locates it with a
trailing or adjusted leading zero count. The portable fallback finishes
that block in scalar order. Short tails never trigger a full-width load.
For the two-sided operation the second scan is restricted to what the
first left behind.

With k removed bytes and fixed width, cost is O(k+1), worst-case O(n)
for n bytes, with O(1) scratch and no allocation. A full probe can inspect
some interior bytes. The six default matches are ASCII code points, so
removing them at the boundaries of valid UTF-8 keeps it valid. The byte
API accepts arbitrary input, and a custom predicate has no such Unicode
guarantee. Use `StringSpan.strip` for the standard text interface.

See the [classic-locale comparison](references.md#byte-text-panels)
and the [wave review](f-series/review-wave02.md).
