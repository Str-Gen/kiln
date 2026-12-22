# D52 · Arc-length lookup

[Example](../../examples/polyline_index.mojo) · [Native checks](../../tests/test_polyline_index.mojo)

`PolylineIndex(points)` snapshots a nonempty open path of bounded
[IntPoints](convex_hull.md). Segments join consecutive vertices.
The final vertex connects back to the first only if explicitly
supplied. Coordinates outside [−10⁹,10⁹] raise. Repeated vertices
are allowed. An all-equal path and a singleton have length zero.

`len(path)` counts input vertices. `prefix_length(i)` gives the
stored Float64 distance to vertex i from vertex zero.
`total_length()` gives the last prefix. Invalid indices raise.
`point_at(s)` returns an owned [Point[2]](../ball-tree.md) on the
path. Require s finite in [0,total_length()]. A stored vertex
distance returns that vertex exactly, including on repeated runs.
Out-of-range distances raise. No method mutates the input and
queries take immutable borrows. Copies of the index are independent.

## Argument and review

Check the whole List. Compute each squared length as in D51, then
convert to binary64 and take the square root. A nonzero segment
has length at least one. Accumulate with D18's compensated sum
and store its rounded value at each vertex. Duplicate vertices
reuse the previous value. Reject a positive length that fails to
advance the rounded prefix. This can matter on long paths beyond
2⁵³ units. A distance expressed as one Float64 cannot distinguish
all unit steps there. The stored prefixes define the interpolation
intervals. They approximate real arc lengths.

The upper-bound search shared with variable histogram axes halves
the unresolved range each step. It returns the last i whose prefix
does not exceed s. Equality picks the final vertex of any run,
all with identical coordinates. Otherwise i+1 exists and its
prefix is strictly greater. Interpolate toward the other vertex
from the nearer end using the stored interval width. This keeps
the weight at most one half and avoids subtracting a near-unit
weight from one. The result uses `Point[2]` from
`datastructures.ball_tree`.

Use binary64 round-to-nearest and avoid reassociation of the
compensated update. The component tasks disable contraction.
Integer coordinates and differences convert exactly. The largest
possible norm is below 3·10⁹ and even Int.max steps could not
overflow Float64. Squared lengths beyond 2⁵³ may round on conversion.
Absolute position accuracy is limited by cumulative distance
rounding, especially on short intervals following long prefixes.
No exact-real or correctly rounded coordinate guarantee is made.

Construction, storage and copy use O(n) for n vertices, including
one copied IntPoint and one Float64 prefix per vertex. Allocation
uses the live length, independent of input capacity. Length, total and prefix access are O(1). Each lookup
takes O(log(n+1)) worst case with O(1) scratch. Lookups return
two scalar coordinates. No SIMD reduction is used because update
order affects the prefix values.

Check all 6,561 four-vertex paths on a 3×3 grid. Compare exact
prefix hits and direct traversal using std.math.hypot at neighboring
representable distances and 17 evenly spaced distances. Allow
2·10⁻¹³ times max(1,total) per coordinate, a conservative absolute
budget for three rounded lengths, traversal and different
interpolation formulas on this small grid. For 65,536 equal
diagonal steps require prefix errors within 2·10⁻¹¹ of i times
the rounded unit length, slightly over one unit in the last place
at the largest total. Check a unit step after a diagonal across
the full coordinate box within 10⁻⁶, covering binary64 spacing
below 5·10⁻⁷ at that accumulated length. Exercise a synthetic
hidden unit increment at 2⁵⁴, repeated points, empty input, bad
indices, nonfinite requests and adjacent out-of-range values.
See the [external replay](horizon.md#d52).
