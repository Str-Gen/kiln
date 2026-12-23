# D122 · Rotating calipers diameter

[Example](../../examples/farthest_pair.mojo) · [Native contracts](../../tests/test_farthest_pair.mojo)

Use [D121's PointPair](closest_pair.md), coordinate checks
and squared-distance bound. Borrow points, validate even a
singleton, and return None below two records. Maximize squared
distance then minimize the increasing input-ID pair. The scalar
result outlives the input. All-equal points give IDs 0 and 1.
Collinear sets with distinct positions use the two extremes.

A convex combination of other positions cannot be a strictly
farthest point. Strict convexity of squared distance also rules
out a tie in the interior of a segment of distinct positions.
Compute the strict [B25 hull](convex_hull.md) on a compact list
and recover the least ID of each vertex by binary search in the
D121 sorted sites. Any diameter realizes parallel support lines
perpendicular to the diameter. Rotate their common direction
until one line includes an edge. Thus every diameter pair appears
as an edge endpoint and an opposite support vertex.

Advance the opposite index while the signed doubled triangle
area increases. Convexity makes that support advance in hull
order as the edge rotates. Equal areas at the maximum mean
the opposite supporting line contains an edge, so test both
its endpoints against both current endpoints. The strict hull
has no third vertex on that supporting line. At most four
pair tests per edge after initialization and O(h) total advances
for h hull vertices. Sorting and ID recovery dominate
O(1+n log(n+1)) time. Peak O(1+n) storage covers sorted sites,
compact points, hull scratch and at most n recovered sites.

Tests compare all distances over 4,096 grid subsets and reversed
inputs with duplicates, 320 rectangles with extra edge points,
cocircular ties and extreme coordinates. A separate 65,537-point
line checks both endpoint IDs and the exact squared distance.
[Comparison](horizon.md#d122).
