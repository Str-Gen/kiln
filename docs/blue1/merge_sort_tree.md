# D69 · Merge-sort tree

[Example](../../examples/merge_sort_tree.mojo) · [Native contracts](../../tests/test_merge_sort_tree.mojo)

`MergeSortTree[T](values)` owns a static index over a borrowed
List or immutable Span. Require copyable, deinitializable,
comparable values with a pure stable strict weak order under
`<`. Equivalence means neither key precedes the other. Keep
that ordering stable throughout the lifetime of the index,
including if keys share mutable storage. Every copy follows
the element's own copy semantics. No borrowed view escapes.

* `len(tree)` gives the number of input positions in O(1).
* `count(start,end,low,high)` counts positions in [start,end)
  with values in [low,high). Reject high < low.
* `count_equal(start,end,key)` counts all order-equivalent
  occurrences in the same position window, including at a
  maximum key with no successor.

Both searches borrow keys and return independent counts.
Require 0 ≤ start ≤ end ≤ n. Invalid windows raise. Empty
position or value intervals give zero. Empty input is valid.

## Invariants and review

Store n leaves at indices n through 2n−1. For i from n−1
down to 1 merge nodes 2i and 2i+1, copying the smaller front
key first (CLRS fourth edition §2.3). The row contains all
and only its descendants in sorted order. Each position occurs
at most once per depth. When n is not a power of two an
internal node can straddle the two ends of the original
array. No node needs a precomputed contiguous index range.

Start with the exact selected leaf interval. Remove its left
entry when the left index is odd, and its rightmost entry
when the exclusive right index is odd. Group the remaining
adjacent pairs into parents. Those pairs are siblings, so
the consumed rows plus the new interval still partition
exactly the chosen multiset of positions. Empty intervals
stop. Count each removed row by subtracting lower bounds,
using an upper bound at the high end for equivalent keys.
The [flat search](../flat-containers.md) helpers compare
borrowed keys without materializing either cut. No result
exceeds the window length.

At most two sorted rows per level require two binary searches
each. Worst-case query time is O(1+log²(n+1)) with O(1)
scratch. Build, storage and independent copy take
O(1+n log(n+1)) under constant-cost element operations.
Preflight 2n row headers and a conservative bound of
n·bit_width(2n−1) key slots for n > 0. Check bytes separately
and skip element division for zero-sized types. Sufficient
physical memory is required.

Compare every position window and all value intervals with
endpoints from −2 to 2 on all 1,093 ternary arrays of length
0–6. Compare membership with pinned Span.binary_search_by
on sorted slices and counts with direct filters. Exercise
extreme keys, invalid bounds, partial spans, duplicate runs
at length 65,537 and copied tables. Instrument one 4,097-key
instance with equal ranks and different String payloads to
check copy and comparison bounds. The [Boost comparison](horizon.md#d69)
covers only the counted results.
