# D121 · Exact closest pair

[Example](../../examples/closest_pair.mojo) · [Native contracts](../../tests/test_closest_pair.mojo)

Borrow a list of [IntPoint values](convex_hull.md). Require both
coordinates within ±10⁹ even on a singleton. Reject oversized
scratch storage. Return None below two records. PointPair holds
distinct original indices first < second and squared_distance.
Minimize the distance, then the ID pair lexicographically.
No input mutation. Copy the result in O(1).

On these 64-bit targets each difference is bounded by 2·10⁹
and the sum of two squares by 8·10¹⁸, below Int.max. Sort by
(x,y,ID) with the pinned stable merge sort. Each duplicate
group's least two IDs are adjacent. Check those zero-distance
ties first, avoiding unbounded work on a repeated coordinate.

## Divide and conquer

Split by rank, saving the right half's first x. Solve each half,
leaving it in y order. Merge into one y-ordered interval. Reuse
the merge space for points whose squared horizontal separation
from the split is at most the best squared distance. Scan prior
strip points backward until squared vertical separation exceeds
the current best. Equality is essential to retain ID ties. Any
crossing pair able to win passes both tests. A shrinking best
can only eliminate irrelevant candidates.

For distance δ between a closest pair within either half, each
half of a 2δ by δ comparison window fits four squares of side
δ/2. Two points from the same half in one square would be closer
than δ. Treat equal-x points by their assigned halves. Thus at
most seven other candidates per point at a merge, with the
two-point base comparing once. The recurrence gives O(n log n)
time for n≥2. Peak storage O(1+n) including two n-entry site
arrays during merging and O(log(n+1)) stack frames.

Tests compare all pairs across 4,096 grid subsets, reversal
with duplicates, seeded clouds and maximum coordinate differences.
A separate 65,537-point collinear case checks the first tied IDs.
[Comparison](horizon.md#d121).
