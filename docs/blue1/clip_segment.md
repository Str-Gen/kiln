# D55 · Exact segment clipping

[Example](../../examples/clip_segment.mojo) · [Native contracts](../../tests/test_clip_segment.mojo)

`clip_segment(a,b,low,high)` intersects the closed segment ab
with the closed coordinate box [low.x, high.x] × [low.y, high.y].
Borrow four IntPoint values. Reject any coordinate outside ±10⁹
or inverted box bounds before clipping. Equal bounds are valid,
as are equal segment endpoints. A miss returns None. Otherwise
the ClippedSegment owns two reduced [RationalPoint](polygon_centroid.md)
values `start` and `end` in traversal order from a to b. A point
hit repeats the point. No coordinate rounding or heap storage.
Time and extra space are O(1) with these fixed integer widths.

## Argument and review

Use a scalar Liang–Barsky parameter interval. Start with
0 ≤ u ≤ 1 and interpolate with weights (1−u,u). Each of the
four inward signed distances has the form (1−u)s + ut.
Two nonnegative endpoints impose no condition. Two negative
endpoints exclude the interval. Otherwise the zero is at
|s|/|s−t|. Keep the portion above that parameter when s < 0
and below it when t < 0. Equality always survives. A reversed
interval is empty. Intersecting these four exact inequalities
retains precisely the feasible parameters, including singletons.
A constant segment inside the box keeps [0,1] and returns its
location twice.

For the axis constraints each of |s|, |t| and |s−t| is at most
2·10⁹. The internal interval helper also admits the B27 line
test bound of 8·10¹⁸. A fraction cross product then fits in
signed 128 bits at up to 6.4·10³⁷. The weighted coordinate
numerators have magnitude at most 8·10²⁷ by convex interpolation.
Reduce only the final points. This avoids growth from chaining
intersection coordinates.

The pinned interval container does not provide affine geometric
clipping. Native tests compare all 625 directed grid segments
against 225 closed grid boxes, including zero extents. An
independent model retains inside endpoints and collects hits
against each side using [B27](segment_intersection.md), then
finds the extrema of the projection along ab. The small grid
bounds its rational dot products. Additional tests cover a
denominator of two billion, tangency at the origin and invalid
late bounds on an obvious miss. No float, tolerance, or external
geometry kernel enters this path.

See [comparison](horizon.md#d55).
