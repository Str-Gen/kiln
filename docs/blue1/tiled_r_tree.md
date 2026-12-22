# D60 · Two-axis R-tree packing

[Example](../../examples/tiled_r_tree.mojo) · [Native contracts](../../tests/test_tiled_r_tree.mojo)

`tiled_r_tree[capacity](boxes,values)` uses the construction and
ownership contract of [packed_r_tree](packed_r_tree.md) with at
least two dimensions. Return an independent dynamic [R-tree](../r-tree.md)
with position IDs. Validate all borrowed boxes before copying
payloads. Reject different lengths or invalid geometry. Empty
Lists give an empty tree. Subsequent inserts, removals, batch
moves and queries follow the same dynamic tree contracts.

This scalar sort-tile-recursive variant uses the two lowest
indexed axes to group entries at **every** level. The pinned
baseline uses only the first lower coordinate and keeps the
resulting order when grouping internal levels. Both preserve
duplicate coordinates and use the exact box union for covers.
The split heuristics on future inserts are unchanged. Expected
use is a static or lightly edited data set with queries along
both axes. Neither layout guarantees sublinear queries.

## Grouping and bounds

For count c and capacity M ≥ 4, form g = ceil(c/M) balanced
groups. The first c mod g groups get floor(c/g)+1 entries and
the rest get floor(c/g). For g > 1, c ≥ (g−1)M+1 implies the
smallest has at least floor(M/2) entries. For g = 1 the root
may be smaller. We allocate one level at a time in a fresh arena.
Its live node IDs are consecutive, so reordering only the next
list of keys leaves every old node and its level intact.

Use the pinned stable merge sort (CLRS fourth edition §2.3)
on lower x coordinates. Take s = ceil(√g) slices, computing
the least s ≥ ceil(g/s) by division to avoid overflowing a
square. Distribute g whole groups among the s slices by the
same quotient and remainder rule. After k groups the entry
offset is k floor(c/g) + min(k,c mod g), at most c.
Stable-sort each slice by lower y. Equal pairs retain input or
previous-level order. Each key occurs exactly once and each
group uses keys from only one slice. No centroid arithmetic
is needed. The third and subsequent coordinates affect
validation, covering and queries but never the sort order.

Preflight sums the exact level sizes down to one and checks
the largest balanced node and total node count in bytes.
There are at most n nodes for n positive inputs since the
number of groups is at most c/2 for c ≥ 2. A key occupies
16 bytes, no more than a box. Reserve explicitly if doubling
a growing allocation might exceed its byte limit. As throughout
the tree, sufficient physical memory is required.

Covers scan children a constant number of times per level.
Counts decrease geometrically, so total time is
O(1+nD+n log(n+1)) plus exactly n payload copies. Storage is
O(1+nD) plus payload storage and O(n+1) temporary keys and
sort buffers. The fill policy and node counts match B32.
Once the tree is returned, no sort keys are retained.

## Review

For M in 4, 5, 7 and 16 audit every size 0 through M²+M+1,
compare occupancies to B32, compare queries with direct scans,
then insert, move, remove and re-audit. Inspect exact grouping
on interleaved stripes and identical coordinates. Use 513
three-dimensional boxes spanning ±1.79e308 and counted copies
to test ownership, a final invalid box and mismatched lengths.
Exercise the original one-dimensional public entry point.
The [workload study](horizon.md#d60) separates extra sorting
from queries and counts candidates independently of timing.
