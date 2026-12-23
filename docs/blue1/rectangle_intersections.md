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

Rank IDs by bottom y with a stable sort. A segment tree over
these ranks stores the maximum active top y per node or Int.min
when empty. Prune a node if its maximum top falls below the
query bottom or its smallest possible bottom exceeds the query
top. Every surviving leaf satisfies both inequalities. Thus
each intersecting pair is emitted at the later arrival and
cannot reappear. A final stable sort orders the pairs.

For one query, nodes straddling the upper bottom-rank cutoff
form a single root-to-leaf path. Any other expanded node is
entirely in the allowed prefix and has a qualifying maximum,
so it is an ancestor of a hit. For t hits there are at most
O(1+(1+t) log(n+1)) visited nodes, and at most 2n−1 node tests
per nonempty search. The UInt128 examined counter includes
pruned nodes. Peak storage O(1+n+k) includes 2n events, two
rank arrays, 4n tree slots, O(log(n+1)) recursion depth, pair
output and sorting scratch. At most n active IDs and n(n−1)/2
pairs. Total O(1+(n+k) log(n+1)) time including the final sort
since k ≤ n². Unrepresentable growth raises before appending
the affected pair. No partial result is published.

Tests compare all 1,296 ordered pairs from the 36 closed boxes
with coordinates in {−1,0,1}. They also check the entire 36-box
set together, 129 seeded batches in both orders, 257 coincident
point boxes and 32,769 simultaneously active disjoint strips.
[Comparison](horizon.md#d128) and
[peak memory](horizon_memory.md).
