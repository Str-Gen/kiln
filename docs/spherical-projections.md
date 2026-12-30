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
The opposite meridian uses the western edge. At latitude φ
in radians, y = asinh(tan φ), equal to
log(tan(π/4 + φ/2)). Its derivative is sec φ, the same
scale factor as along a parallel. Compute the cosine as
the sine of the distance from the nearer pole to preserve
the last representable latitudes. Either pole or an invalid
meridian raises `SphericalError.coordinate`. This is a
spherical Mercator with no clipping to a square map.

[Dateline example](../examples/mercator.mojo) · [Tests](../tests/test_mercator.mojo)
