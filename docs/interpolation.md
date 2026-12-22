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
