# D128 · Closed rectangle intersection reporting

[Example](../../examples/rectangle_intersections.mojo) · [Native contracts](../../tests/test_rectangle_intersections.mojo)

Borrow [IntRect](rectangle_union.md) values. Require ordered
corners, coordinates in ±10⁹ and representable input and output
storage. Include point and line rectangles and edge and corner
contacts. Return a RectangleIntersections value containing all
distinct input-ID pairs i < j in lexicographic order, peak_active
and examined. Equal rectangles retain their distinct IDs.
Empty gives no pairs and zero counters. The result owns its
output and costs O(1+k) to copy for k pairs.

Sort x events with all arrivals before departures at equal x,
then by ID. Query each arrival before inserting it. The active
set therefore contains exactly the earlier arrivals whose closed
x intervals meet the current one. This includes zero-width
records at the current x. Remove each ID at its right endpoint.
Record the maximum live count after insertions.

Rank IDs by bottom y with a stable sort. A
[priority search tree](https://doi.org/10.1137/0214021) covers
these ranks. Each node holds the active ID with the highest top
among its ranks that no ancestor holds. So a node without an ID
has an empty subtree. Insertion pushes the lower top down toward
its rank. Removal pulls up the higher child. Both take one path.

Bisect the ranks for the first bottom above the query top. Skip
later ranks. Stop at a node whose top falls below the query
bottom, since all tops under it are no higher. Report the other
IDs within the rank limit. Thus each intersecting pair is emitted
at the later arrival and cannot reappear. Two stable counting
sorts by ID order the pairs in O(n+k).

Nodes straddling the rank limit form a single root-to-leaf path.
Any other expanded node reports its own ID. For t hits a query
tests O(1+log(n+1)+t) nodes. The UInt128 examined counter includes
nodes that stop the search. Peak storage O(1+n+k) includes 2n
events, three arrays by ID or rank, under 4n tree slots, a stack
of O(log(n+1)) nodes, pair output and one more copy for sorting.
At most n active IDs and n(n−1)/2 pairs. Total O(1+n log(n+1)+k)
worst-case time. Unrepresentable growth raises before appending
the affected pair. No partial result is published.

Tests compare all 1,296 ordered pairs from the 36 closed boxes
with coordinates in {−1,0,1}. They also check the entire 36-box
set together, 129 seeded batches in both orders, 257 coincident
point boxes, nested and shared bottoms around powers of two, and
32,769 simultaneously active disjoint strips. Each batch also
checks the counter against its bound.
[Comparison](horizon.md#d128) and
[peak memory](horizon_memory.md).
