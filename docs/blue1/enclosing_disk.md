# D124 · Smallest enclosing disk with a support witness

[Example](../../examples/enclosing_disk.mojo) · [Native contracts](../../tests/test_enclosing_disk.mojo)

Borrow [integer points](convex_hull.md) with both coordinates
within ±10⁹. Reject out-of-range inputs. Empty gives None.
Otherwise return a rounded Float64 center and radius and an
owned list of one to three original IDs whose own smallest disk
is the answer. Coincident points may share one representative.
A singleton has radius zero. Copies of returned disks cost O(1).

## Construction

Permute IDs by deterministic incremental swaps with seed 12401.
The outer loop maintains the minimum disk of the prefix. If
the next point A lies outside, recompute the prefix with A on
the boundary. A prefix violation B under that constraint likewise
requires A and B on the boundary. Start this inner scan from
their diameter. A further violation C uniquely determines the
circle through A, B and C. Store a counterclockwise triple.
Reconsider earlier points in the nested loops only when a new
constraint is introduced.

To justify a forced boundary, write squared radius as the maximum
squared distance from the center, or as squared distance to an
already forced point. With one or more points forced, admissible
centers satisfy perpendicular-bisector equalities for forced
points and linear inequalities for all others. This is a convex
region. If a newly violated constraint were slack at the new
optimum, a short step toward the old optimum would stay feasible
and strictly improve the radius. The same argument applies to
the initial unconstrained solve using the maximum of squared
distances. Each nested problem is therefore feasible. A third
distinct collinear point cannot be forced with A and B, as no
finite circle has three distinct collinear boundary points.

## Arithmetic and support

One-point membership uses equality, diameter membership a dot
product. For a triple translate A to zero. Let [u,v] denote
the determinant and q(v) the squared norm. A point X is outside
exactly when

    q(X)[B,C] − q(B)[X,C] − q(C)[B,X] > 0.

Each q is at most 8·10¹⁸. A triangle inside the coordinate
square has doubled area at most 4·10¹⁸ (maximize successively
over the square's corners). Thus the sum of absolute values
is at most 9.6·10³⁷, inside signed 128-bit range. Compute center
offset numerators from squared lengths times coordinate
differences with denominator twice [B,C]. Each numerator has
magnitude at most 3.2·10²⁸, so the support direction cross
products are bounded by 1.28·10³⁸. Compute the absolute center
numerators before conversion to avoid cancellation.

A minimum disk's center lies in the convex hull of its boundary
points, since otherwise moving toward that hull would reduce
the radius. The last defining triple can be only part of a
larger cocircular set. From A, order the other boundary points
by chord direction. Those directions lie in an open half-plane
and follow circular order. Take the nearest on each side of the
ray to the center, or an exact antipode if present. The arc gap
across this ray cannot exceed a semicircle by the convex-hull
property. These points with A form a triangle containing the
center, or a diameter pair on equality. This certifies minimality
even with multiple equivalent defining triples.

All support decisions are exact. Use Float64 division on rational
coordinates and take the norm of the relative center for radius.
The square's circumscribed disk gives a radius below 1.42·10⁹.
Assume binary64 round-to-nearest with unit roundoff u = 2⁻⁵³.
The integer numerators are formed exactly. Two conversions and
a division give relative error below 4u for each nonzero ratio.
The center lies in the input square. Its two coordinate errors
and the two query subtractions perturb the distance vector by
at most √2 (4u·10⁹ + u·2.01·10⁹), below 0.95·10⁻⁶ in norm.

The sum of two rounded squares and its square root add at most
3u relative error in the norm. This contributes below 0.95·10⁻⁶
at query distances up to 2.83·10⁹. For the radius, combine 4u
on the offset vector with 3u on the norm for an absolute error
below 1.11·10⁻⁶. The final subtraction adds below 0.32·10⁻⁶.
Together these bounds fit the default absolute radial slack
of 4·10⁻⁶. Exact zero terms stay zero. All nonzero intermediate
magnitudes here are in normal range. No relative allowance is
added. The O(1) contains query rejects invalid points and
negative or nonfinite tolerances. A zero tolerance uses the
rounded disk directly. Radius comparisons in the small direct
model allow 1e−10 for coordinates within ±20.

Worst time O(1+n³), including at most n singleton, choose(n,2)
diameter and choose(n,3) triple updates. The fixed shuffle gives
no worst-case improvement. Peak scratch is one n-entry ID list
and constant scalar state. Tests enumerate all possible one-,
two- and three-point disks on every 3×3 subset, reversed orders
with duplicates and 512 seeded pairs of clouds and cocircular
inputs. Recheck the support alone and large translated cases.
[Native measurements](horizon.md#d124).

## Additional AMD range check

On the D128 clean package the native scratch driver
`experiments/D128/scaled.mojo` tested all 65,535 nonempty
subsets of a 4×4 lattice. Visit index k = (5j+7) mod 16 for
j = 0,…,15. Multiply each coordinate of (k mod 4, floor(k/4))
by 666,666,666 then subtract 999,999,999. Compare the returned
radius with exhaustive disks on the small lattice scaled back
up, and separately recompute it from the support alone.
The largest observed absolute radius error and the largest
positive distance excess were both 2.384185791015625·10⁻⁷.
D121 and D122 also agreed with all exact pair distances and
ID ties on those transformed inputs. Intel replay pending.
