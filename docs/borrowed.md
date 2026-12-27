# Joining, slicing and projecting borrowed values

Use `JoinedView` for logical indexing across two buffers. Use
`sliced_view` to restrict either a join or a [strided view](lazy-ranges.md).
Use `map_keys` and `map_values` to inspect one field of a sequence
of pairs. All four keep the original cells in place.

```mojo
from std.collections import MutSpan
from datastructures import map_values

var rows: List[Tuple[String, Int]] = [("east", 42), ("west", 25)]
var counts = map_values(MutSpan(rows))
for ref value in counts:
    value += 1
print(rows[0][0], counts[0])
```

This prints `east 43`. Only the second field changed.

| Operation | Runnable example | Checks |
|---|---|---|
| Join | [Two writable spans](../examples/joined_view.mojo) | [Lengths, writes and slices](../tests/test_joined_view.mojo) |
| Slice | [A reversed stride](../examples/sliced_view.mojo) | [Nested windows and original offsets](../tests/test_sliced_view.mojo) |
| Keys | [Field names](../examples/map_keys.mojo) | [Move-only values](../tests/test_map_keys.mojo) |
| Values | [Update counts](../examples/map_values.mojo) | [Move-only records and subspans](../tests/test_map_values.mojo) |

Run `pixi run example-map-values` or `pixi run test-joined-view`.
See [source](../src/datastructures/borrowed.mojo) and
[comparisons](f-series/review-wave44.md).

## Indexing across a join

`JoinedView(a, b)` borrows two spans of the same element type, in
that order. Either can be empty. It rejects a total length exceeding
`Int.max` with `ViewError.size_overflow`. The length is the sum of
the source lengths. Logical position `len(a)` is the first position
in b when b is nonempty. If the spans overlap, the corresponding
positions see the same cell.

A write requires **both** sources to be mutable. A returned reference
may point into either source. Keep both alive while it is in use.
`segments()` returns the two read-only spans for bulk consumers.
This also works on a window that crosses the boundary.

## Logical slices

`sliced_view(view, start, end)` requires
`0 <= start <= end <= len(view)`. The result contains positions
start through end − 1. An empty slice at the end is valid. Slicing
a join returns a join and preserves source order. Slicing a strided
view keeps the signed step. `part.offset(i)` still addresses the
original span, even after nested slices or reversals.

## Field projections

Pass a span of `Tuple[K, V]`. Keys are always read-only. Values
retain the mutability of the span. Both projections preserve order
and repetitions. A key need not be unique, hashable or ordered.
Accessing one field needs no copy of the other.

## Common contract

Invalid indices and slice bounds raise `ViewError.index_out_of_bounds`.
Views and their copies share storage. Keep every backing store alive
and in place for the lifetime of the dependent views, cursors and
references. Indexing and direct loops can borrow move-only elements.
For a copyable selected element the standard iterator interface also
supports consumers such as prefix scans. Construction, copying,
indexing and each iterator step take O(1) work and space excluding
any requested element copies. No view allocates a new data buffer.
