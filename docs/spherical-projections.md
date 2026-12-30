# Spherical projections

All maps use the unit sphere. Coordinates are distances in
sphere radii, with no false easting or northing. Multiply
both by the radius to obtain map lengths. Geographic inputs
are [canonical points in degrees](spherical-paths.md).
`ProjectedPoint(x,y)` stores two Float64 values, east then
north, by value. Construction accepts any bits. Each inverse
checks the domain. Scalar construction and queries take
constant time and space and leave their arguments unchanged.

Each map's `forward(p)` produces a projected point.
`forward_many[width](points)` borrows a contiguous span and
returns an independent list in input order. Select width
1, 2, 4 (default) or 8. The implementation gathers full
groups starting at any input offset and finishes with
scalar operations. Empty gives empty. Failure exposes no
partial result. Work and output space are O(1+n) for n
points and scratch is bounded by the chosen width. Expect
roundoff differences between lane widths.

## E381 · Mercator

`Mercator(meridian=0)` requires a finite longitude in
[−180,180]. Subtract the central meridian, wrap the
difference to [−180,180) and convert to radians for x.
The opposite meridian uses the western edge. Preserve
tiny differences crossing the dateline by subtracting half
turns first. Use the exact subtraction residual to choose
the side if rounding alone places a point at the cut. In
that case x can round to positive π. At latitude φ
in radians, y = asinh(tan φ), equal to
log(tan(π/4 + φ/2)). Its derivative is sec φ, the same
scale factor as along a parallel. Compute the cosine as
the sine of the distance from the nearer pole to preserve
the last representable latitudes. Either pole or an invalid
meridian raises `SphericalError.coordinate`. This is a
spherical Mercator with no clipping to a square map.

[Dateline example](../examples/mercator.mojo) · [Tests](../tests/test_mercator.mojo)

## E382 · Inverse Mercator

Use `inverse(ProjectedPoint(x,y))` for one geographical
point or `inverse_many[width](points)` for a span. The
batch ownership, complexity, width choices, failure and
empty semantics are those of the forward map. Nonfinite
x or y and |x| > π raise `SphericalError.coordinate`.
Both strip edges denote the same meridian.

Undo the wrap by adding the central meridian to the
angle x. Since tan is increasing on the open latitude
range, atan(sinh y) inverts the northing. The angular
distance to the closer pole is 2 atan(exp(−|y|)), less
than 9×10⁻¹⁸ radians for |y| > 40. Clamp y there before
taking sinh to avoid overflow. An extreme finite northing
can round to a pole, with canonical longitude zero.

[Grid example](../examples/inverse_mercator.mojo) · [Tests](../tests/test_inverse_mercator.mojo)

## E383 · Stereographic

`Stereographic(center)` owns the center's east, north
and outward frame. At a pole use longitude zero. The
origin of the map is the tangent point. For a unit
vector (e,n,u) in this frame, the line from (0,0,−1)
through it meets the tangent plane at
(x,y) = 2(e,n)/(1+u). The distance from the origin is
2 tan(θ/2), where θ is the central angle.

Near the opposite point evaluate the same projection
using 1+u = (e²+n²)/(1−u). Divide each tangent component
by its norm first and divide by the norm again after
multiplication by 2(1−u). This avoids cancellation when
u rounds to −1 and avoids squaring a tiny norm. The
antipode or an unresolved tangent there raises
`SphericalError.ambiguous`. Nonfinite projected results
raise `SphericalError.overflow`. An error anywhere
invalidates a batch. As in other maps, callers should
allow for the conditioning at the cut.

[Polar station](../examples/stereographic.mojo) · [Tests](../tests/test_stereographic.mojo)

## E384 · Inverse stereographic

Use `inverse` and `inverse_many` as in E382 with the
entire finite plane as domain. Both signed zero pairs
map exactly to the center. Any nonfinite input raises
`SphericalError.coordinate`. The intersection with the
unit sphere in the local frame is

```text
(4x, 4y, 4−x²−y²) / (4+x²+y²).
```

Substitution gives unit norm and recovers x,y on the
forward map. Only direction matters, so drop the positive
denominator. Divide each of x, y and 2 by
max(2, |x|, |y|) before evaluating the homogeneous
quadratics. The new vector has norm between one and
three. Rotate back into the geographic frame and recover
both angles with atan2. Extremely distant plane points
can round to the antipode. Polar longitude is canonical
when the latitude rounds to a pole.

[Polar inverse](../examples/inverse_stereographic.mojo) · [Tests](../tests/test_inverse_stereographic.mojo)

## Lane arithmetic

The scalar forward maps use the pinned sine routine.
Vector maps reuse the [small-angle series](../src/datastructures/_reduced_trig.mojo)
from uniform sphere sampling. Reflect latitudes into
[0°,45°] before converting to radians. Compute paired
sine and cosine of a half meridian difference, then
double via the product and square identities. The
alternating series on [−π/4,π/4] stop at degree 17
and 16, so the exact-arithmetic truncation errors are
at most (π/4)¹⁹/19! and (π/4)¹⁸/18!. Floating arithmetic
and angle conversion also round. The default geodesic
frame and the final incomplete group retain the scalar
trigonometric formulas.
