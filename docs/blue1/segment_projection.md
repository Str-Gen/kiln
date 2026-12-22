# D51 · Exact point-to-segment distance

[Example](../../examples/segment_projection.mojo) · [Native checks](../../tests/test_segment_projection.mojo)

`project_to_segment(p, a, b)` borrows three [IntPoints](convex_hull.md)
and returns the closest point of the closed segment ab and its
squared Euclidean distance from p. `SegmentProjection.point` is an
owned [RationalPoint](polygon_centroid.md). The reduced nonnegative
fraction `squared_numerator / squared_denominator` uses signed
128-bit integers with a positive denominator. For equal endpoints
choose that point. All three inputs must lie in the B25 coordinate
range, otherwise raise. No input is changed. No borrowed data escapes.

## Argument and review

Write v=b−a. The squared distance to a+tv is a quadratic with
derivative 2(t v·v−(p−a)·v). Select a for a nonpositive dot
product, including the zero vector, and b when the dot reaches
v·v. Otherwise t is the dot divided by v·v. For this interior
case the squared perpendicular distance is the squared area
determinant divided by v·v. Reduce the point and squared distance
separately. No tolerance, square root or floating cast is needed.

After checking all inputs the coordinate differences are bounded
by 2·10⁹. Squared norms and the magnitudes of dot products and
B25 turns are at most 8·10¹⁸, within Int. Promote before squaring
the determinant or multiplying by the positive denominator.
The square is at most 6.4·10³⁷ and the unreduced coordinate
sums are at most 2.4·10²⁸ in magnitude, both safe in signed
128 bits. The branch and GCD reductions take bounded scalar work
and O(1) space at these fixed widths.

Check the closest point by collinearity, betweenness and the
two endpoint inequalities (p−q)·(endpoint−q) ≤ 0. Together
these imply that no point on the segment is closer. Recompute
the squared distance from q by 256-bit cross multiplication
and require reversal symmetry. Each residual component after
scaling is at most 1.6·10²⁸ in magnitude, so the two squared
terms times the distance denominator are below 4.1·10⁷⁵.
Compare reduced values with std.math.gcd when both fit Int.
Exercise all 15,625 triples on each of two grids (−2…2 and
the two extremes, their inner neighbors and zero), 2,048
full-scale seeded triples (5101), exact rational fixtures,
endpoint ties and invalid inputs. See the [external replay](horizon.md#d51).
