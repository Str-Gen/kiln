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

### Distance batches

Complete groups in `distances` need only the angle. Compute
both half-angle squares independently by applying the
haversine identity to the target and to its antipode.

```text
c = cos φ cos ψ
a = sin²((ψ−φ)/2) + c sin²(Δ/2)
b = sin²((ψ+φ)/2) + c cos²(Δ/2)
θ = 2 atan2(√a, √b)
```

Here a = sin²(θ/2) and b = cos²(θ/2). Each is a sum
of nonnegative terms. Use the same reduced longitude h
and swap sin²(h/2) and its complement on the far side.
Since |h| ≤ π/2, computing the complement loses no small
longitude residual. If either square is below 10⁻²⁸⁰
in any lane, repeat that group in the local frame.
Its norms use direct sums of squares for bounded unit
components and the scaled stdlib hypot below that same
threshold. This leaves ample margin above binary64
underflow. Independent evaluations, including the scalar
tail, may differ by rounding.

## E322 · Bearings

`a.initial_bearing(b)` and `a.final_bearing(b)` report the
forward heading at departure and arrival on the shorter
great-circle arc. Measure clockwise from local north in
[0,2π) radians. Both use O(1) time and storage. At a pole
use the frame with longitude zero. East points along
longitude 90, north along longitude −180 at the north
pole or 0 at the south pole.

The departure tangent has components proportional to
(e,n). Take atan2(e,n). For the arrival tangent resolve
the return direction at b and negate both components.
Map a rounded full turn back to zero. If both components
are zero, raise `SphericalError.ambiguous`. This includes
coincident points, exact antipodes and directions lost to
underflow. A distance that rounds to π can still have a
well-resolved direction. Small perturbations of nearly
antipodal endpoints can change this direction significantly.

Run `pixi run test-spherical-bearing` for the
[direct tangent checks](../tests/test_spherical_bearing.mojo)
and `pixi run example-spherical-bearing` for
[a transatlantic route](../examples/spherical_bearing.mojo).

## E323 · Great-circle interpolation

`GreatCircleArc(a,b)` owns the two endpoints, local frame,
initial unit tangent and smaller angle θ. A repeated point
makes a constant arc. Raise `ambiguous` at antipodes or
when a distinct pair has no resolvable tangent. Retrieve
the endpoints by value with `start()` and `end()` and the
angle in radians with `angle()`. All scalar operations use
O(1) work and storage. No input is changed.

* `arc.at(t)` returns the point at fraction t of the total
  length. Require finite t in [0,1] or raise `fraction`.
  Preserve the exact supplied positions at the ends and
  everywhere on a constant arc.
* `arc.sample[width](fractions)` owns the sampled points in
  the given order, even for unordered or repeated fractions.
  Use width 1, 2, 4 (default) or 8. Empty input gives empty.
  Check every fraction, with no partial output on error.
  Work and output storage are O(1+n) for n fractions with
  constant temporary space. The output must fit in memory.

Normalize (e,n) after dividing by its largest absolute
component. In the plane of the resulting tangent T and
starting vector A, return the unit vector
A cos(tθ) + T sin(tθ). This traces the shorter arc at
constant angular speed. Resolve it back to latitude and
relative longitude with atan2 and wrap once. Rotating
through tθ avoids dividing by sin θ when θ is close to π.
Like the positions, computed coordinates are rounded.
Near a pole small positional errors can cause large
longitude changes. Compare positions by angular separation.

Run `pixi run test-spherical-interpolation` for the
[sine blend and path checks](../tests/test_spherical_interpolation.mojo)
and `pixi run example-spherical-interpolation` for
[a Pacific crossing](../examples/spherical_interpolation.mojo).

## E324 · Great-circle and segment distances

These queries borrow a position P and use O(1) time and
space. Scaled queries have the same default radius, range
and overflow checks as `SphericalPoint.distance`.

* `arc.cross_track(p, radius)` measures signed distance to
  the full great circle. Positive means left of travel.
  For example, north is positive on an eastbound equator.
  A constant arc gives `ambiguous` before radius validation.
* `arc.distance_to(p, radius)` returns the nonnegative
  shortest distance to the finite arc. A constant arc
  returns the distance to its only point.
* `arc.closest(p)` returns a position by value and its arc
  fraction. Prefer the start at an exact computed tie or
  for a constant arc. As with other floating queries the
  chosen minimizer may change near a tie.

Let A and T be the initial unit vector and tangent.
The left normal is N = A × T. Write x, y and z for the
components of P along A, T and N. The signed angle is
atan2(z, hypot(x,y)). Its magnitude is the distance to
the complete great circle on the unit sphere.

The nearest point on the finite arc maximizes the dot
product x cos δ + y sin δ over [0,θ]. When x and y both
vanish all positions tie. Otherwise the unconstrained
maximum occurs at atan2(y,x) modulo a full turn. If that
angle is on the arc, use it for the fraction and the
absolute cross-track angle for the distance. Otherwise
the only possible maxima are the two endpoints. Compare
both even when the projection is behind the start, since
the end can be closer across the other side of the sphere.

Run `pixi run test-cross-track` for the
[normal and sampled checks](../tests/test_cross_track.mojo)
and `pixi run example-cross-track` for a
[projection past the end](../examples/cross_track.mojo).
