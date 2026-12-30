# Spherical paths

Use a sphere with a chosen radius. All input coordinates
are binary64 **degrees**, longitude first. Central angles
and headings use radians. Lengths have the same unit as
the radius. This model omits flattening and altitude.

## E321 · Positions and distances

`SphericalPoint(lon, lat)` requires finite longitude in
[−180,180] and latitude in [−90,90]. Otherwise raise
`SphericalError.coordinate`. Store the dateline at −180
and either pole at longitude zero. Treat signed zeros as
one coordinate. Access the canonical degrees with
`longitude()` and `latitude()`. Equality compares exactly
after canonicalization. Values own two numbers, copy by
value and borrow all arguments for queries.

* `a.central_angle(b)` returns the smaller angle in [0,π].
  Coincident points have distance zero. Antipodes are
  π radians apart even though the path is ambiguous.
* `a.distance(b, radius)` scales this angle. The radius
  defaults to 1. Require a positive finite scale, raising
  `radius` otherwise. Raise `overflow` on a nonfinite result.
* `a.distances[width](points, radius)` returns an independent
  list in input order. The same scale checks apply even to
  an empty span, which produces an empty result. No partial
  result escapes an error. Choose width 1, 2, 4 (default)
  or 8. Process complete groups then a bounded scalar tail.

Scalar operations use O(1) time and storage. The batch runs
in O(1+n) time with O(1) scratch and O(1+n) output space
for n points. No input is changed. The radius multiplies
a rounded angle, so angles below binary64 range can round
to zero even with a large scale.

## Local frame

Let φ be the starting latitude, ψ the target latitude and
Δ the difference in longitude. Resolve the unit vector to
the target along east, north and outward from the start.

```text
e = cos ψ sin Δ
n = cos φ sin ψ − sin φ cos ψ cos Δ
u = sin φ sin ψ + cos φ cos ψ cos Δ
θ = atan2(hypot(e,n), u)
```

The orthonormal frame makes u the cosine and the nonnegative
tangent length the sine of the central angle. This keeps
resolution near both zero and π. Compute each latitude
cosine as the sine of its distance from the nearer pole.
Use the longitude residual h from the nearer of the start
meridian and its opposite. Reduce in degrees, splitting
a wrap into differences from ±180. For the opposite
meridian subtract the half turn from the larger-magnitude
longitude first. The subtraction is exact there, which
keeps small offsets from an antipode.

Write s as +1 on the near side and −1 on the far side.
Then cos Δ = s(1−q) with q = 2 sin²(h/2).
For |ψ−sφ| ≤ π/2 use the equivalent expression
n = sin(ψ−sφ) + s sin φ cos ψ q. This avoids subtracting
near-equal products at close or nearly antipodal positions.
Beyond that band the two terms in the direct north
projection reinforce one another. The pinned standard
library supplies the SIMD trigonometry, norm and atan2.

Run `pixi run test-spherical-distance` for direct
[Cartesian chord checks](../tests/test_spherical_distance.mojo)
and `pixi run example-spherical-distance` for
[a dateline crossing](../examples/spherical_distance.mojo).
