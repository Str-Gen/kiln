# D74 · Offline rectangle sums

[Example](../../examples/rectangle_weights.mojo) · [Native contracts](../../tests/test_rectangle_weights.mojo)

`rectangle_weights(points, regions)` borrows Lists of
`WeightedPoint(x,y,weight)` and [IntRect](rectangle_union.md).
Coordinates are signed Int and weights signed Int64. For each
rectangle in input order return the exact Int64 total over
[left,right) × [bottom,top). Unit weights count points.
Duplicates contribute separately. Empty rectangles and absent
points give zero. Empty region batches give an empty List.

This operation compares coordinates without subtracting them,
so it supports Int.min and Int.max directly. A coordinate at
Int.max cannot be covered by any representable exclusive upper
bound. Reject inverted bounds, unrepresentable workspace sizes
and any final sum outside Int64. All input is unchanged on
success or failure. Returned totals are independent snapshots.

## Half-open event sweep

Sort point indices by x. For each nonempty rectangle schedule
a subtraction at its left boundary and an addition at its right
boundary, each tagged with the original query index. Sort these
events by coordinate. Consume all points with x strictly smaller
than the current boundary before processing that event. Thus
all events at a shared x see the same state, and a point at
x contributes to a rectangle beginning there but never to one
ending there.

Sort and deduplicate the y coordinates. The wide one-dimensional
Fenwick tree over these ranks holds precisely the weights inserted
so far. Lower bound (the existing [flat container](../flat-containers.md)
primitive) gives the number of ranks strictly below a threshold,
even for a missing coordinate. Subtract the prefix at bottom from
that at top to get the current strip. The right strip minus the
left strip counts each included weight exactly once. Stable
sorting uses the pinned fixed insertion runs and iterative merge
passes. This is the ordered event technique behind
[rectangle union](rectangle_union.md) with a different sweep
aggregate.

## Bounds and review

For n points and q rectangles, sorting costs
O(1+(n+q) log(n+q+1)). Every point enters at most once.
Each insertion or prefix uses O(1+log(n+1)) worst-case work.
Thus the sorting bound covers the whole batch. Storage including
output and sort workspaces is O(1+n+q). Validate buffer and
doubled event counts before allocation. Wide block sums, strips
and answers use signed 128-bit scalars as in [D73](fenwick_2d.md).
Every sum over a subset has magnitude at most n × 2⁶³, safe
under the size checks. Narrow only the final answers. Memory
must be available.

Direct scans check each of 25 singleton positions on a 5 × 5
lattice against all 784 rectangles on seven endpoints per axis.
Repeat with empty data, signed duplicates and reversed order.
Check 3,073 points against 1,537 queries (seed 7401) by scanning
and with the dense grid. Exercise extremes of both coordinate
axes, signed weight cancellation across large strips, overflow,
invalid requests, copies and 65,537 duplicates. No matching
pinned stdlib operation identified. See [measurements](horizon.md#d74).
