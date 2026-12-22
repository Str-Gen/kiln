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
