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

Think of a merge-sort tree (CLRS fourth edition §2.3) whose
blocks hold 2ʲ consecutive positions, each block listing its
positions in key order. Fractional cascading links a rank in a
block to the matching ranks in its two halves. Because a block is
the merge of its halves, that link needs one bit per entry: whether
the entry came from the right half. A prefix count of those bits
gives the rank in the right half, and the rest is the rank in the
left half. So only the root keeps its keys, in one sorted List,
and every level keeps a [rank bitset](bit_rank.md).

Build by sorting positions by key with the stable stdlib merge
sort, then partition each block stably from the top level down.
Both halves stay in key order. The last block may be short, but
its left half is full whenever its right half has an entry, so
every block starts at its first position.

A query searches the root twice, with the
[flat search](../flat-containers.md) helpers that compare borrowed
keys, and gets the sorted ranks [first,last) of the value interval.
All keys below a cut form a prefix of every block, so the ranks
stay exact at every level however ties were ordered. Count entries
with position below end by one walk to the block containing end,
adding the left half whenever the walk turns right. Subtract the
same count for start.

Two binary searches and two walks of one O(1) bit count per level
take O(1+log(n+1)) worst-case time with O(1) scratch. Only the
binary searches compare keys. Build takes O(1+n log(n+1)) time.
Storage and copies take n keys and O(1+n log(n+1)) bits, under
constant-cost element operations. Preflight the byte size of the
key and position buffers. Sufficient physical memory is required.

Compare every position window and all value intervals with
endpoints from −2 to 2 on all 1,093 ternary arrays of length
0–6. Compare membership with pinned Span.binary_search_by
on sorted slices and counts with direct filters. Exercise
extreme keys, invalid bounds, partial spans, duplicate runs
at length 65,537 and copied tables. Instrument one 4,097-key
instance with equal ranks and different String payloads to
check copy and comparison bounds. Check random windows at lengths
around 64-bit word and 512-bit block boundaries. The [Boost comparison](horizon.md#d69)
covers only the counted results. Its timings describe the earlier
O(log²(n+1)) query.
