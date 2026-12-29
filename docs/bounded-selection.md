# Stable copies to bounded outputs

These operations borrow an input span and replace elements of initialized
output spans. Supply disjoint storage for all spans. No buffer is resized
and no references are retained. Empty input does no work and gives zero
counts. Each write copies the source value and destroys the old destination
value. Unwritten slots keep their values. Element copy, destruction and
predicate work are additional to the stated bounds.

## F209 · Partition copy

[Example](../examples/partition_copy.mojo) · [Tests](../tests/test_partition_copy.mojo)

`partition_copy(source, matches, rejects, selected)` tests items once in
source order. True routes to matches, false to rejects. Stop **before**
the first item whose own destination is full, even if the other has space.
A full buffer alone does not stop progress into the other buffer. The
returned `PartitionCounts` has `matched`, `rejected` and their sum
`consumed()`. Resume with the suffix starting at that sum and fresh
output space. A blocked item has been tested but has not been copied or
consumed. Resumption tests it again. Use a repeatable predicate if this
choice must stay the same.

At each step both written prefixes equal the corresponding subsequences
of the consumed input. Appending to one prefix preserves their order, and
the capacity check leaves both intact on failure. This gives O(1 + c)
work for c consumed items and O(1) auxiliary space, with exactly c copies
and c + 1 tests on a short return or c tests on completion. This adapts
the partition invariant of CLRS, fourth edition §7.1 to two stable
destinations. [Stable partition](sequence-rearrangement.md) instead
moves records inside one buffer. Two `std.iter.filter` traversals give
the corresponding complete output sequences for a pure predicate.
