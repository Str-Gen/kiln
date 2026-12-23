# D58 · Filtered nearest records

[Example](../../examples/filtered_nearest.mojo) · [Native contracts](../../tests/test_filtered_nearest.mojo)

`tree.knn_intersecting(point,window,k)` borrows a valid
[point](../ball-tree.md) and [closed box](../r-tree.md) of
the tree's dimension. Select only records whose boxes intersect
the window, including contact. Rank by exact squared distance
from the point to each **whole record box**, then by ascending
stable ID. The query point may lie outside the window. Return
SpatialNeighbors with three owned fields.

* `records` holds up to k SpatialRecord copies, nearest first.
  Copy independence follows payload copy semantics.
* `visited_nodes` counts nodes whose entries were scanned.
* `examined_entries` counts all scanned entries, including
  rejected branches and leaf records.

A negative k, nonfinite point or invalid window raises before
searching, even on an empty tree. Empty input and k = 0 give
an empty result with zero counters. No eligible hit also gives
an empty result, possibly with nonzero counters. Mutation,
removal and clear do not invalidate returned copies.

## Argument and review

Reuse the [exact nearest search](../r-tree.md#nearest-closed-boxes)
with a predicate applied before computing each distance. The
ordinary query accepts every box. The filtered query rejects
a branch only when its enclosing box misses the window. Every
descendant lies inside that box, so rejection is safe. A
matching cover can still include ineligible records. Repeat
the predicate at the leaves.

The frontier orders nodes by exact lower bound. The best
heap holds up to k eligible records with the worst retained
record at its top. A branch at the cutoff distance can improve
the answer by ID, so branch ID −1 precedes all real ties.
Stop only on a strictly worse lower bound. Pop the best heap
in reverse rank order, copying only the selected records and
then reversing the List. This scalar traversal is sensitive
to branch rejection, irregular heap operations and exact multiword
carry propagation. It shares the existing arithmetic tests.

For E examined entries and h selected records, time is
O(D+E(D+log(E+1))+hD) plus payload costs. Scratch is O(E+1)
including the two heaps. Output and independent copies each
need O(1+hD) plus payloads. Allocate the record List only after
the hit count is known. In particular k = Int.max on a miss
does not allocate an n-record result. The frontier covers
disjoint nonempty subtrees, so neither heap exceeds n items.
For nonempty searches check space for twice n candidate slots
against Int.max bytes and check the exact output capacity.
This also bounds both Int counters by ample margin since every
internal node has at least two children. Allocation requires
the selected storage to be available.

No matching spatial predicate is exposed by the pinned stdlib.
Tests compare against pinned stable sorting of independently
filtered integer distance ranks through 800 seeded insert,
delete and query steps. Check exact node and entry counts on
a disjoint window, a single matching point, a complete scan
and equal-distance overlap. Separate probes distinguish ranking
a whole box from ranking its clipped part, verify payload
isolation and resolve subnormal gaps beside opposite maximum
coordinates. The ordinary nearest and R-tree runners also
exercise the shared search after refactoring.

See [comparison](horizon.md#d58).
