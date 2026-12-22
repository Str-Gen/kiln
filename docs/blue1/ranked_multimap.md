# D05 · Ranked multimap

[Example](../../examples/ranked_multimap.mojo) · [Native contracts](../../tests/test_ranked_multimap.mojo)

`RankedMultiMap[K,V]()` owns copyable keys and values. As in
[B05](flat_multimap.md), a pure stable strict weak order defines
equivalence, even for distinguishable keys. All ranks are zero-based
and can change on mutation. No reference or iterator escapes.

* `insert(key, value)` consumes the row and returns its current rank,
  immediately after all older equivalent keys. Exhausted UInt64
  tickets or an unrepresentable count raise unchanged. An empty map
  can restart ticket numbering.
* `rank(key)` counts smaller keys and `upper_rank(key)` includes
  equivalents. Absent probes return the insertion boundary. `count(key)`
  gives the multiplicity. `range_count(lo, hi)` counts the half-open
  key interval [lo, hi), raising for reversed bounds. Every count and
  rank is zero on an empty map for valid bounds.
* `select(i)` returns an owned MapEntry copy. `erase(i)` returns such
  a copy and destroys the stored row. Invalid ranks, including any
  rank on an empty map, raise before mutation. The results survive
  mutation, transfer or destruction according to element copy semantics.
* Construction, move and `len(map)` take O(1). The operations above
  take worst-case O(log(n+2)) time and constant scratch, plus element
  costs. Copying costs O(n+1) time and storage with logarithmic stack.
  The map owns O(n) nodes. Destruction is iterative and linear.

## Why these bounds hold

Order each [order-statistic tree](../order-statistic-tree.md) record by
(key, ticket). Insertion tickets increase strictly, so rotations cannot
disturb equivalent-key order. For a lower rank, the predicate that a
row's key precedes the query is true on a prefix. At each true node
count its left subtree and the node, then descend right. At a false
node descend left. For the upper rank include equivalents in this
prefix. Subtraction gives both multiplicities and interval counts.
Selection follows subtree sizes. Erasure finds and deletes the unique
selected pair. See CLRS 4th ed., chapters 13 and 17.1–17.2.

There are only a constant number of red-black descents and at most
one fixed-size node allocation per edit. Charge separately for
comparisons, moves and destruction. Rank and range queries need no
element copies. Selection copies one row. Erasure can also copy a
successor during two-child deletion. Allocation follows the underlying
tree. Dependent node visits and ownership changes are scalar.

## Review and evidence

After each of 1,500 deterministic edits (seed 501), compare every
selected key and insertion serial with an independently stable sorted
List using `builtin/sort.mojo`. Check both ranks, multiplicity,
interval counts and the returned rank or erased row. The original
tree tests cover rotations and subtree sizes. A 4,096-row equivalence
class with individually tagged representatives must count in at most
52 key comparisons and drain in original order. Additional checks
exercise deep copies, invalid ranks and an exhausted insertion counter
without invalidating prior rows. The [external replay](horizon.md#d05)
checks rank and selection on integer keys.
