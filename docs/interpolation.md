# Checked interpolation

See [the module](../src/datastructures/interpolation.mojo), the
[runnable examples](../examples/interpolation.mojo) and the
[tests](../tests/test_interpolation.mojo). Run `pixi run example-interpolation`
and `pixi run test-interpolation`. Use binary64 with gradual underflow,
round-to-nearest-even, `--fp-mode contract=off` and explicit fused operations.
The pinned stdlib supplies scalar math and containers. It has no matching
numerical interpolation types in the inspected math or algorithm modules.

Inputs are read-only spans. Constructors validate and own independent
copies. No pointers to caller storage survive, and failures leave it
unchanged. Queries accept finite coordinates only in the closed domain.
All failures use `InterpolationError`. No extrapolation or mutation
occurs. Distinguish invalid inputs from a failure of floating-point
evaluation. Error tolerances below apply to the stated fixtures.
Narrow cells amplify coordinate error, large slopes amplify value
error and near zeros only absolute accuracy may be meaningful.

Run the [native driver](../benchmarks/interpolation.mojo) following the
[clean package protocol](horizon.md#verification-method). All timings
use CPU 3, two warmup batches and seven measured batches. Tables give
median ns per operation (MAD) unless labeled otherwise. Time preparation
including validation, allocation and disposal separately from queries
against a reused instance. Keep the constructed object and each query
result. Check full outputs before measuring and compare separately with
[external Boost executables](references.md#c37--bilinear-grid).

## C37 · Bilinear grid

`BilinearGrid(values, rows, cols, dx, dy, x0, y0)` maps (i,j) to
`values[j*cols+i]`. Steps default to one and origins to zero. Reject
either dimension below two or a mismatched flat size. Division and
remainder validate the product without multiplying untrusted dimensions.
Validate the column axis, then the row axis, then the finite data.
For N=rows×cols construction and copies take O(N) time and space.
The grid stores N Float64 values and constant axis metadata.
`value(x,y)` checks x then y and uses O(1) time and scratch.

### Uniform axis contract

For m knots require m≤2⁵³, finite origin a and finite positive step h.
Each knot tᵢ is the rounded fused result of i×h+a. Check increasing
finite knots, finite adjacent differences and offsets, and

    i−1 ≤ q(tᵢ) < i+1,    q(x) = rounded(rounded(x−a)/h).

Nonnegative q is monotone. Between tᵢ and tᵢ₊₁ the integer part of
q is at least i−1 and at most i+1. Cap it at m−2. Compare with
both candidate endpoints and shift one cell if needed. This locates
a containing pair even when the last knot rounds slightly beyond
the expected normalized index. Fractions use the actual rounded
endpoints, so every grid knot reproduces its exact stored value.
At a=10¹⁶ and h=3, offsets are 0,4,6,8,12. A collapsed axis or
one that fails the coordinate bound is rejected.

Interpolate horizontally twice, then vertically. Expanding yields
the four nonnegative products of the horizontal and vertical
weights, summing to one. Affine interpolation on each axis thus
reproduces a+bx+cy+dxy in exact arithmetic. Endpoint branches
preserve input values. For opposite signs, blend directly to avoid
an overflowing subtraction. With matching signs, add a scaled
difference to the nearer endpoint using a fused operation.

Tests cover every grid with 2…9 rows and 2…12 columns on a dyadic
bilinear surface, a guarded random 9×17 sample using explicit
four-term integer weights, copy lifetime, rounded cells, subnormal
spacing, extreme ordinates and invalid shapes and domains. The
timing preflight independently checks both full grids at knots
and every probe via four integer coefficients summing to 256.

On each host 686,220 scaled outputs matched exactly. The 20
timing groups cover five sizes and four operations. At 513 rows
the grid retains 2,109,456 bytes of observations. Construction
favored Kiln on AMD and Boost on Intel at this size. The native
lookup took longer for all three access patterns on this grid.
The rounded-knot checks and endpoint branches remain in place.

| Fixture | Intel native | Intel Boost | AMD native | AMD Boost |
|---|---:|---:|---:|---:|
| Build 9×10 | 164 (0.86) | 50.9 (0.066) | 79.1 (0.078) | 61.7 (0.018) |
| Build 513×514 | 8.93e+04 (2.8e+02) | 8.21e+04 (1.1e+03) | 9.96e+04 (95) | 1.33e+05 (7e+02) |
| Random 513×514 | 23.6 (0.069) | 6.6 (0.19) | 10.8 (0.016) | 6.18 (0.0056) |
| Row 513×514 | 10.4 (0.0078) | 5.53 (0.16) | 10.3 (0.095) | 3.98 (0.0012) |
| Boundary 513×514 | 22.6 (0.099) | 5.34 (0.086) | 10.4 (0.11) | 4.97 (0.0037) |


## C38 · Cubic Hermite curves

For a vector trajectory use [parametric paths](parametric-curves.md).
For evenly spaced periodic or finite signals use
[cardinal interpolation](cardinal-interpolation.md).

See [choosing a curve](shape-interpolation.md) for tangent estimation
with PCHIP and modified Akima, custom slope rules and interpolation
from data with two or three supplied derivatives.

`CubicHermite(x, values, slopes)` requires three equally long arrays
with at least two entries. Validate strictly increasing finite knots
with representable adjacent widths, then finite observations, then
finite first derivatives. Preparation and copies take O(n) time and
space for three owned arrays. `value` and `derivative` take O(log n)
worst-case time and constant scratch. Use the [upper bound](bounds.md)
minus one, capped at n−2. Return exact data for either endpoint.

With a left endpoint a, width h, t=(x−a)/h, s=1−t and observations
y₀,y₁ and derivatives m₀,m₁, the cubic is

    (1−w)y₀ + wy₁ + ht s (s m₀ − t m₁),    w=t²(3−2t).

The derivative is

    6ts(y₁−y₀)/h + s(1−3t)m₀ + t(3t−2)m₁.

Substitution at t=0 and t=1 gives both values and both derivatives.
Those conditions determine the cubic uniquely since a difference
would need four zeros counting multiplicity. Adjacent segments
therefore agree to first order. Compute from the nearer endpoint
so subtracting a normalized coordinate from one cannot erase a
small displacement. On reversal swap the endpoint data and negate
the slope correction in the value formula. Differentiating reverses
the sign again. The secant in the derivative always uses the
original orientation.

For tiny t, multiply the far observation by t before forming the
second power. If the ordinate difference overflows, halve both
operands and double the derivative weight. If division still
overflows, multiply by a scaled weight before dividing. Each
method separately reports `arithmetic_failure` on a nonfinite
result. In particular a finite interpolated value is still available
when the derivative overflows. Extreme scale separation, cancellation
and subnormal intermediates can still cost precision.

The tests reproduce a global cubic at 1,313 points on nonuniform
intervals. A second model solves the remaining two coefficients
in the power basis on 128 seeded segments. Compare 33 positions
per segment within 5×10⁻¹³ times max(1,|expected|), allowing for
coefficient cancellation. At the nearest representable point
inside either endpoint, require absolute differences from the
endpoint below 10⁻¹¹ for values and 10⁻⁹ for derivatives. Here
h≥1/8, |y|≤15, |m|≤16 and x≤257. Each displacement
is below 6×10⁻¹⁴. The second derivative is bounded by 13,056
there from the formulas. Thus the first derivative changes by
less than 8×10⁻¹⁰ and remains below 17 in that neighborhood. Check tiny and huge inputs,
including a 10⁻²⁰⁰ offset multiplied twice into 10³⁰⁰.

In the [comparison](references.md#c38--cubic-hermite-curves)
of 459,496 values and derivatives on each host, the largest
absolute difference was 2.85×10⁻¹⁴ rounded up and the largest
scaled difference was below 2.02×10⁻¹⁴. The 20 timed groups
showed different results on the two CPUs. In particular at
4,097 knots the native random value query had a lower median on
Intel and a higher median on AMD. Ordered queries at 17 knots
favored Boost on both machines.

| Fixture | Intel native | Intel Boost | AMD native | AMD Boost |
|---|---:|---:|---:|---:|
| Random value, 17 | 24.3 (0.14) | 34.8 (0.25) | 10.4 (0.034) | 4.35 (0.0012) |
| Ordered value, 17 | 11.3 (0.017) | 8.15 (0.015) | 10.2 (0.0024) | 4.37 (0.0012) |
| Build, 4,097 | 5.28e+03 (9.7) | 1.23e+04 (28) | 5.61e+03 (7.1) | 5.18e+03 (12) |
| Random value, 4,097 | 71.8 (0.12) | 118 (0.36) | 50.4 (0.39) | 45.2 (0.48) |
| Random derivative, 4,097 | 61.9 (0.2) | 113 (1.2) | 49.8 (0.53) | 48 (0.7) |
| Ordered value, 4,097 | 38.1 (0.15) | 68.4 (0.072) | 32.5 (0.47) | 34.7 (0.45) |


## C39 · Uniform cubic spline

`UniformCubicSpline(values, step, origin, left_slope, right_slope)`
requires n≥2 finite values and a [checked axis](#uniform-axis-contract)
with defaults step=1 and origin=0. Either end independently accepts
a finite first derivative or defaults to natural, meaning zero
second derivative. Use the actual rounded knot widths. This avoids
assuming that neighboring differences remain equal after rounding.
The stored data are two independent n-element arrays and a constant
axis description. Construction uses O(n) time and O(n) temporary
space. Copies cost O(n). Each `value` and `derivative` call takes
O(1) time and space by C37 location and C38 segment evaluation.

For an interior knot i let h₋ and h₊ be the adjacent interval
widths, s₋ and s₊ their secants, and w=h₋/(h₋+h₊). Equating
the second derivatives of the neighboring Hermite cubics gives
the tridiagonal equation for the knot derivatives m,

    (1−w)mᵢ₋₁/2 + mᵢ + wmᵢ₊₁/2 = 3((1−w)s₋ + ws₊)/2.

Natural ends have diagonal one, neighbor coefficient 1/2 and
right side 3s/2 for the adjacent secant. A clamped end is an
identity row. Each row has diagonal one and off-diagonal sum at
most 1/2. For any vector, take a row of maximum magnitude to see
that the infinity norm of its image is at least half the input
norm. The system is nonsingular and the inverse has norm at most
two. This controls the solve. Small widths can still amplify errors
when forming the secants from nearby observations.

Eliminate one lower coefficient per row and back substitute.
If the previous transformed upper coefficient lies in [0,1/2],
the next pivot is at least 3/4. The next upper coefficient is
again at most 1/2 since the original off-diagonal sum is at most
1/2. This holds from the first row. Save just the transformed
upper diagonal and reuse the output array for secants, right sides
and solution. Natural and clamped two-point systems follow the
same equations.

Halve ordinates before differencing when the change overflows.
Reject infinite secants and a nonzero change with a rounded zero
secant. For the solve scale all slopes by 1/16 above a peak
magnitude of 10³⁰⁰ or by 2⁵¹² below 10⁻²⁰⁰. Undo the scaling
and reject nonfinite results. Restore specified endpoint slopes
exactly. A very wide dynamic range can still lose small terms.

The independent model prescribes integer second derivatives in
multiples of six, interpolates them linearly, then integrates twice.
For n=2…50 and all four endpoint combinations, compare every knot
and seven interior points per interval to the resulting known
cubic. The 2×10⁻¹³ scaled budget covers the solve and evaluation
on these dyadic fixtures. Check constant and affine functions,
sensitivity to a single slope change, large offsets, two-point
intervals, extremes and rejection paths. Before timing, check
the tridiagonal residual at every interior knot and compare every
query with a separate power-basis evaluation to 10⁻¹³ absolute.

The [clamped comparison](references.md#c39--uniform-cubic-spline)
covered 494,262 scalar outputs per host with maximum absolute
difference below 1.78×10⁻¹⁵ and maximum scaled difference below
10⁻¹⁵. In the 20 timing groups, construction at 65,537 elements
slightly favored Kiln on AMD. All three kinds of query at this
size favored the Boost spline on both machines. Natural and mixed
ends are outside this timing comparison.

| Fixture | Intel native | Intel Boost | AMD native | AMD Boost |
|---|---:|---:|---:|---:|
| Build, 17 | 227 (7.2) | 153 (5.4) | 207 (0.26) | 187 (0.078) |
| Build, 65,537 | 8.49e+05 (2.4e+04) | 7.26e+05 (1.1e+04) | 7.35e+05 (2.9e+02) | 7.5e+05 (5.1e+02) |
| Random value, 65,537 | 24.9 (0.82) | 8.64 (0.13) | 14.8 (0.0098) | 7.51 (0.0025) |
| Random derivative, 65,537 | 16.5 (0.83) | 8.9 (0.18) | 10.4 (0.0043) | 8.69 (0.0049) |
| Ordered value, 65,537 | 19.2 (0.15) | 8.5 (0.0087) | 14.6 (0.014) | 7.41 (0.0018) |


## C40 · Barycentric rational interpolation

`BarycentricRational(x, values, degree)` owns two equal, nonempty
finite arrays and n scaled weights. Require increasing knots with
finite total width, and 0≤d<n for the local degree d. Also bound
d by Int.max divided by 4096 for exponent arithmetic. A single
sample admits d=0. Copying takes O(n) time and space. Construction
takes O(n(d+1)) worst-case time. Each `value` query takes O(n)
worst-case time and constant scratch, with an O(log(n+1))
exact-knot check by binary search. No extrapolation occurs.

### Identity and work bound

On window i…i+d let Pᵢ be the local degree-at-most-d Lagrange
polynomial. Floater–Hormann interpolation is the weighted sum of
these Pᵢ divided by the sum of the same window factors

    λᵢ(q) = (−1)ⁱ / ∏ (q−xⱼ),    i ≤ j ≤ i+d.

Inside a gap (xₖ,xₖ₊₁) every straddling window has the same sign
(−1)ᵈ⁻ᵏ. The entirely left windows start at that sign at the
nearest such window and alternate with strictly decreasing
magnitude outward. The entirely right windows do the same.
Thus the denominator cannot vanish in exact arithmetic, including
d=0. At knots return the observation directly. For data from any
polynomial of degree at most d, each Pᵢ already equals the target
and the quotient reproduces it.

Expand the local Lagrange products, once for the numerator and once
for the constant one in the denominator. The result is a ratio of
sums of wₖyₖ/(q−xₖ) and wₖ/(q−xₖ). Up to one common sign,
wₖ is (−1)ᵏ times the sum over windows containing k of the reciprocal
products of |xₖ−xⱼ| for j≠k. No cancellation occurs inside a weight.
Form the first product in O(d+1). When moving the window right one
place, multiply by the departing distance and divide by the new
distance. There are at most d shifts per knot. This accounts for
the degree in the construction bound even when d grows with n.

### Numerical review

Keep each positive weight as a normalized fraction times an integer
power of two. Use `std.math.frexp` on finite factors, rebalancing
after every operation. Each distance changes the exponent by at
most 1,075 and the same-sign sum adds at most ⌈log₂(d+1)⌉ bits.
The degree cap leaves room for differences of exponents as well.
Accumulate numerator and denominator separately, with compensation
relative to each running maximum exponent. On an exponent increase
rescale the previous total. Terms more than 1,022 powers down may
be dropped. Limit explicit powers in the pinned `ldexp` to normal
range and round back into subnormals at the end. This supports
extreme spacings. Very small contributions can still disappear
when large numerator terms nearly cancel.

Raise `ill_conditioned` when the denominator's magnitude is at
most 16(d+1)×2⁻⁵² times the sum of absolute contributions. This
heuristic accounts for rounding through O(d) weight updates.
It detects serious cancellation without certifying accuracy on
every accepted input. Quotient error can grow with the reciprocal
relative denominator and the ordinate scale. A nonfinite result
raises `arithmetic_failure`.

The initial scalar path scales both sums independently. For a faster
scalar path, check beforehand that the weight exponent spread is at
most 240, the total width at most 2²⁴⁰ and every nonzero ordinate
magnitude in [2⁻²⁴⁰,2²⁴⁰]. Also require the nearest knot distance
to be at least 2⁻²⁴⁰. Divide all weights by the largest weight's
power of two. Nonzero numerator contributions then have magnitudes
between 2⁻⁷²¹ and 2⁴⁸⁰. Even adding Int.max such terms leaves
ample exponent headroom. The denominator contains a term at least
2⁻²⁴¹ in magnitude. The cancellation check leaves the quotient
finite. Use the same compensated sums on this branch.

Compare all d at n=1…12 against direct window factors and
individually constructed Lagrange polynomials. Test a cubic against
the pinned `std.math.polynomial.polynomial_evaluate` and one
representable step to either side of the knots. Allow 2×10⁻¹¹
times max(1,|expected|) on polynomial and direct-window checks
for cancellation at high degree. Compare both scalar paths,
check spacings 4×2⁻¹⁰⁷⁴, 10⁻²⁵⁰ and 10²⁵⁰, and verify a linear
query at the minimum subnormal. A 129-knot equispaced global
polynomial at x=0.5 exercises the cancellation error.

In [44,872 pairs](references.md#c40--barycentric-rational-interpolation)
per host, the largest absolute discrepancy was below 1.13×10⁻¹¹.
The scaled discrepancy was below 9.60×10⁻¹⁴. All 12 native query
groups improved with the checked common exponent. At n=4,097,
d=3 the fully scaled baseline took 13,100 (26) ns on Intel and
20,300 (1.7) on AMD. Keep the fully scaled path for extreme
ranges. Boost double had the lower median at that query size.
The 24 paired timing groups include both construction and queries.

| Fixture | Intel native | Intel Boost | AMD native | AMD Boost |
|---|---:|---:|---:|---:|
| Build 8, d=3 | 182 (0.37) | 158 (0.32) | 349 (0.043) | 80.2 (0.078) |
| Query 8, d=3 | 16.7 (0.12) | 12.2 (0.0052) | 17.1 (0.0099) | 6.14 (0.0012) |
| Build 4,097, d=3 | 9.58e+04 (1.8e+02) | 8.71e+04 (74) | 2.44e+05 (2.1e+02) | 3.76e+04 (35) |
| Build 4,097, d=7 | 2.27e+05 (5.1e+02) | 2.28e+05 (4.9e+02) | 6.25e+05 (6.2e+02) | 1.21e+05 (2.7e+02) |
| Query 4,097, d=3 | 6.08e+03 (2.2) | 5.67e+03 (24) | 6.82e+03 (1.3) | 2.77e+03 (6.6) |
