# Planar polylines

Pass an immutable span of [`IntPoint`](blue1/convex_hull.md) vertices
with each coordinate in [−10⁹, 10⁹]. All operations validate coordinates
before using geometric shortcuts. Inputs remain unchanged and no reference
escapes the call. Returned lists own their storage. Save the original order
when interpreting indices. Editing the input later can change their meaning.
Invalid inputs raise `Error`. All integer bounds assume 64-bit `Int`.

## Simplification

[`simplify_polyline(points, tolerance)`](../examples/simplify_polyline.mojo)
returns increasing source indices. Keep both endpoints even if they coincide.
An empty input produces an empty list and a singleton produces `[0]`.
Require a finite, nonnegative tolerance in coordinate units.

Douglas–Peucker compares every interior vertex with the closed segment
between the current endpoints. Split at the first maximum strictly above
tolerance. Otherwise emit the interval's left endpoint. A stack visits
left children first and the final right endpoint is emitted once. The
terminal intervals partition the edges, so every discarded vertex is
within tolerance of its retained segment. This local guarantee does
not imply minimum output size or preservation of topology.

`SegmentDeviation` accepts a compile-time alternative to the default
`EuclideanDeviation`. Supply a totally ordered `Score` and pure static
`limit(a, b, tolerance)` and `score(p, a, b)` operations. Higher scores
mean greater deviation. Units may vary between segments. Propagate
unsupported-input errors. The [vertical policy](../tests/test_simplify_polyline.mojo)
illustrates this for strictly increasing abscissae.

For the Euclidean policy let D = max(1, |b−a|²). The score is D times
the squared distance. It is the square of the cross product for an
interior projection and D times a squared endpoint distance otherwise.
Dot and cross products fit signed 64 bits and scores fit unsigned 128 bits.
Compare the integer score with floor(D × tolerance²). A tolerance below
2⁻³² gives zero and one at least 2³² covers every possible score. In
between, multiply the squared 53-bit significand by D in three 64-bit
words, then shift. Exact ties remain ties even near the coordinate limit.

With constant-time scores each interval costs at most O(n) and there
are O(n) intervals. Worst-case time is O(1+n²) for repeated one-sided
splits. Both explicit stack and output use O(1+n) space.

## Densification

[`densify_polyline(points, max_length, max_points=...)`](../examples/densify_polyline.mojo)
returns `List[Point[2]]` in binary64 coordinates. Require a positive
finite length and a nonnegative output budget. Empty input stays empty.
Every original vertex, including a duplicate, appears in order.
An edge of length L gets floor(L / max_length) **inserted** vertices.
This follows the Boost Cartesian convention even at exact multiples.
For example a 3–4–5 edge with a limit of 5 gets one midpoint.

The first pass counts using rounded binary64 lengths and division.
Guard each conversion and addition against the byte-size limit and
the requested budget before allocating. The second pass interpolates
at equal fractions of each edge. Allow for rounding in the length
test and coordinates. A budget limits the number of vertices and
does not guarantee available physical memory. With m returned points
the cost is O(1+n+m) time and O(1) scratch beyond the output.

## Discrete distances

Both paths must be nonempty. Use width 1 (default), 2, 4, 8 or 16.
Widths group complete blocks of independent squared distances and
handle remaining vertices individually. A squared distance is at most
8 × 10¹⁸. All ordering decisions are exact before the final conversion
to `Float64` and square root.

[`discrete_frechet_distance[width](a, b)`](../examples/discrete_frechet.mojo)
minimizes the largest vertex separation in a walk from the first pair to
the last. Advance either index or both by one. If a diagonal walk followed
by steps along the longer path meets the lower bound from the endpoints,
it is optimal. Otherwise the best cost at each pair equals its squared
separation or the cheapest predecessor cost, whichever is larger.

Keep the shorter dimension as a rolling row. Above and diagonal are
known before each group. Write d for the current squared separation.
As a function of its left neighbor, the cell clips that neighbor to
`[d, max(d, min(above, diagonal))]`. Compose consecutive clips by
clipping both endpoints of the earlier interval into the later one.
Associativity of composition permits a prefix scan within each group.
The work is O(nm) for the fixed supported widths, with O(min(n,m)+width)
scratch and O(log width) shuffle stages per full vector.

[`directed_hausdorff_distance[width](a, b)` and `discrete_hausdorff_distance[width](a, b)`](../examples/discrete_hausdorff.mojo)
maximize the nearest target distance, in the first direction or over
both directions respectively. A single target at or below the best
completed distance rules out a strict improvement for that source.
Probe the diagonal and immediate neighbors first. For the other
sources scan the targets in order until the bound holds or the row
ends. Once that has tested 8 m log₂ m targets and m > 16, copy the
m targets into a k-d tree. Halve each block at the median of its wider
side down to 16 points and keep its bounding box. A search visits the
nearer child first. It skips boxes no closer than the nearest target
so far and stops once the bound holds. Only the final source needs its
first target, found by one last scan.

Building takes O(m log m) time and O(m) scratch. For scattered vertices
a search visits O(log m) blocks, so O((n+m) log m) work is typical. No
box excludes anything when all targets are equally far from a source,
as with samples of a circle around its center. The worst case stays
O(nm) with O(m) scratch.

`HausdorffDistance` owns `squared`, `first_index`, `second_index` and
`from_second`. Call `distance()` to take the root. Ties keep the first
source, then the first target and prefer the forward direction. Even
when `from_second` is true the first index refers to a. These distances
consider vertices only. Adding samples can change either result.

[Tests, comparison differences and timings](f-series/review-wave17.md)
