# Uniform splines and vector curves

## E249 · Centered cardinal basis

[Source](../src/datastructures/cardinal_b_spline.mojo) · [Example](../examples/cardinal_b_spline.mojo) · [Tests](../tests/test_cardinal_b_spline.mojo)

`cardinal_b_spline[n, d](x)` evaluates the d-th derivative of the
centered unit-knot B-spline of degree n. The default d = 0 gives the
value. Use degrees 0 through 64 and derivatives 0, 1 or 2 with n ≥ 2
for the second derivative. These compile-time limits bound the work
array at 64 vectors. The result is zero for |x| > (n+1)/2.
For discontinuities use the average of the two limits.

* Degree zero is the indicator of the unit interval centered at zero,
  with value 1/2 at ±1/2. Its classical derivative vanishes away
  from those endpoints. Asking for a derivative there raises
  `SpecialFunctionError.domain`.
* The degree-one tent has derivative zero at the center, +1/2 at
  −1 and −1/2 at 1.
* The quadratic's second derivative is −2 for |x| < 1/2 and 1 for
  1/2 < |x| < 3/2. At the two radii it is −1/2 and 1/2 respectively.

`cardinal_b_spline_many[n, d, width](xs)` copies no inputs and
returns a fresh list of the corresponding length. Accept widths
1 (default), 2, 4 and 8. Empty input yields an empty list. A
nonfinite argument raises `SpecialFunctionError.nonfinite_argument`.
Errors carry the first offending position, zero for scalar input.
Neither call retains a reference or mutates any input.

### Evaluation and bounds

Bₙ is the convolution of n+1 centered unit boxes. Its derivative
is the difference Bₙ₋₁(x+1/2) − Bₙ₋₁(x−1/2), by differentiating
the sliding integral. Repeating gives the second difference.
Each convolution preserves symmetry, the unit integral and the
sum of all integer translates. That sum is one for the original
box including at jumps and zero after differentiation.

For n above two start with tents. In row j, entry k represents
Bⱼ(u) at u = |x| + k − (n−j)/2. The uniform Cox–de Boor recurrence
combines adjacent entries using weights ((j+1)/2 − u)/j and
((j+1)/2 + u)/j. The two arguments in row j−1 differ from u by
−1/2 and +1/2. Thus each left-to-right update preserves the
invariant with one fewer live entry, reaching d+1 entries in row
n−d. Apply d differences and reflect the odd derivative. The first
derivative at zero is set exactly. Roundoff can dominate a small
difference near a root, and a tiny tail can underflow to zero.

This recurrence uses O(1+n²) operations and O(1+n) local storage
per lane. Exterior scalar points take constant work. A batch of
m points uses O(1+m(1+n²)) worst-case work and O(width·(1+n))
scratch beyond the output. SIMD across points preserves each
lane's operation order. The pinned standard library has no spline
counterpart. Tests include independent truncated-power sums,
partition and parity identities, shifted subspans and tail widths.

## Owned uniform interpolation

[Source](../src/datastructures/uniform_splines.mojo) · [Grid conventions](interpolation.md)

The spline constructors copy finite observations, leaving borrowed
input unchanged on success and failure. Copies own independent arrays.
Use a positive finite step h (default 1) and finite origin (default 0).
As for `UniformCubicSpline`, require increasing finite knots
`Float64(i).fma(h, origin)` with finite differences whose normalized
indices admit a one-cell repair. Queries check the closed interval
and interpolate in the local fraction of the actual rounded cell.
Derivatives use the nominal h. Thus on a poorly resolved grid they
describe the intended uniform model, even if adjacent rounded widths
differ. Choose a smaller origin for better resolution.

Failures use `InterpolationError`. Too few samples give
`invalid_shape`, invalid grids give `invalid_axis`, and nonfinite
observations or boundary data give `nonfinite_data`. A nonfinite
query gives `nonfinite_argument` and extrapolation gives
`out_of_domain`. The library returns observations and supplied
endpoint data exactly at their corresponding knots.

Form derivatives in unit-grid coordinates by multiplying by the
appropriate power of h using separate mantissas and exponents.
For extreme inputs rescale the observations and these constraints
by a common power of two. Reject a scale that loses any observation
on a round trip or maps a nonzero endpoint constraint to zero.
Both cases and nonfinite results give `arithmetic_failure`.
Interior differences and small outputs still incur rounding and may
underflow. Each construction takes O(n) worst-case work and scratch,
including the axis scan. Each copy uses O(n) time and space. Queries
take constant time and scratch, and leave the spline unchanged.
The pinned stdlib supplies no matching interpolation types.

## E250 · Quadratic interpolation

[Example](../examples/uniform_quadratic_spline.mojo) · [Tests](../tests/test_uniform_quadratic_spline.mojo)

`UniformQuadraticSpline(values, step, origin, left_slope, right_slope)`
requires n ≥ 3. Supply optional endpoint derivatives independently.
An omitted slope uses the quadratic through the nearest three
samples. In unit coordinates the left derivative is
(−3y₀ + 4y₁ − y₂)/2. Reverse and negate for the right derivative.
Use `value(x)` and `derivative(x)` for the C¹ curve and its slope.

The polynomial pieces meet halfway between adjacent samples. Let
rᵢ be the unit-grid derivative at sample i and mᵢ the one at the
following midpoint. Integrating the two linear halves of the
derivative on cell i yields

    mᵢ = 2(yᵢ₊₁ − yᵢ) − (rᵢ + rᵢ₊₁)/2.

Linearity across the interior sample requires 2rᵢ = mᵢ₋₁ + mᵢ.
Substitution gives a tridiagonal system with bands (1,6,1) and
right side 4(yᵢ₊₁ − yᵢ₋₁). The known endpoints reduce the problem
to n−2 unknowns. Each elimination pivot is 6 minus the previous
reciprocal, hence at least 5 by induction. Forward elimination and
back substitution uniquely determine the n slopes. Store them
alongside the observations. At each query recover one midpoint
and integrate the linear derivative from the nearer endpoint.
Tests independently sum squared positive parts with breaks at the
midpoints, and cover all four endpoint modes on global quadratics.

## E251 · Quintic interpolation

[Example](../examples/uniform_quintic_spline.mojo) · [Tests](../tests/test_uniform_quintic_spline.mojo)

`UniformQuinticSpline(values, step, origin, left_slope, right_slope,
left_second, right_second)` takes finite first and second derivatives
at the endpoints. Each can be omitted independently. Supply all four
to use as few as two samples. Estimating a missing first derivative
requires seven samples, estimating a missing second derivative
requires eight. Use `value(x)`, `derivative(x)` and `derivative[2](x)`.
The derivative order is checked at compile time.

Differentiate the polynomial through the nearest seven or eight
samples to estimate endpoint data. The one-sided weights for order
d satisfy Σwⱼjᵏ = d! when k = d and zero for the other powers
through degree 5+d. Subtract the endpoint observation before summing
and reverse the sign for the first derivative at the right. Constants
then have exactly zero derivatives.

### Matching four derivatives

On each cell use the unique quintic Hermite interpolant with given
values and two derivatives at each end. The values, slopes and
second derivatives are shared between cells. In unit coordinates
write zᵢ = (2pᵢ,qᵢ), where p and q are the first and second derivatives.
Equating the third and fourth derivatives at interior knots gives

    Bᵀ zᵢ₋₁ + A zᵢ + B zᵢ₊₁ =
        (60(yᵢ₊₁ − yᵢ₋₁), 20((yᵢ₊₁ − yᵢ) − (yᵢ − yᵢ₋₁)))
    A = diag(32,6)
    B = [[14,−4],[4,−1]].

The block matrix is positive definite. To see why, set all sample
values and the outer derivative data to zero. On each cell integrate
the squared third derivative by parts three times. The sixth derivative
vanishes inside each cell. The remaining endpoint terms are the
third derivative times q minus the fourth derivative times p.
Substitution of the endpoint quintics and summation gives three
times the quadratic form of the displayed matrix. Zero energy
would give a single quadratic across all cells by continuity of
the first two derivatives. The left endpoint data force it to be
identically zero. This also proves uniqueness.

Subtract the known endpoint contributions. Eliminate each block
using the previous normalized upper block, so the next pivot is
the positive-definite Schur complement. Check the first diagonal
and determinant before each inverse. Two Float64 lanes store each
column. A forward and backward pass use O(n) operations and memory.
The resulting C⁴ curve retains one observation and one derivative
pair per sample. The two-sample case needs no solve.

For ordinary queries use the [factored Hermite basis](shape-interpolation.md)
from the nearer end. In both uniform splines a non-knot local distance
below 10⁻⁴⁰ selects Horner evaluation with separate binary exponents
for the distance ratio and partial results. A small normalized power
can otherwise round to zero before multiplication by a large sample.
Tests cover exact endpoint data, all 16 boundary modes, truncated
fifth powers, reversal, underflow and output overflow.

## E252 · Vector barycentric rational curves

[Source](../src/datastructures/vector_barycentric.mojo) · [Example](../examples/vector_barycentric.mojo) · [Tests](../tests/test_vector_barycentric.mojo)

`VectorBarycentricRational[m](times, points, degree)` owns an
interpolating curve in a positive compile-time dimension m. Choose
a borrowed span of `Array[Float64,m]` or a [CurvePoints](parametric-curves.md)
provider of matching dimension. Copy each of n points once in
increasing index order. Original storage is unchanged and unneeded
after construction. Returned arrays are independent values. Copies
of the curve own independent data. Querying the length is O(1).

Use the same requirements and `InterpolationError` cases as
[scalar Floater–Hormann interpolation](interpolation.md). Require
equal nonempty inputs, strictly increasing finite times of finite
total width, finite coordinates and 0 ≤ degree < n, with degree
at most Int.max // 4096 for exponent arithmetic. Reject nonfinite
query arguments and extrapolation. Return exact observations at
knots. A single sample with degree zero admits only its own time
and has a zero tangent. Severe denominator cancellation raises
`ill_conditioned`, unrepresentable outputs raise `arithmetic_failure`.
No matching vector interpolator exists in the pinned standard library.

### Shared weights and knot derivatives

Compute the same signed local weights wᵢ as the scalar interpolator
once per time. For `value(t)` away from knots divide the coordinate
sums of wᵢyᵢ/(t−xᵢ) by the common sum of wᵢ/(t−xᵢ). For
`tangent(t)` choose a nearest sample p and multiply both sums by
t−xₚ. The new weights and their derivatives are

    qₚ = wₚ, q′ₚ = 0
    qᵢ = wᵢ(t−xₚ)/(t−xᵢ)
    q′ᵢ = wᵢ(xₚ−xᵢ)/(t−xᵢ)²    for i ≠ p.

Write D = Σqᵢ and T = Σqᵢ(yᵢ−yₚ). The value is yₚ + T/D.
Its tangent (T′ − (T/D)D′)/D remains defined at t = xₚ. This
avoids dividing by a very small distance to the nearest sample
and subtracting two almost equal curve values. Separate binary
exponents keep intermediate weights and differences in range.
The denominator guard compares the absolute sum result with
16ε(degree+1) times the sum of absolute contributions, ε = 2⁻⁵².

Sliding each node's window costs O(1+degree) work per sample.
For O(m) point access, construction takes O(n(m+degree)) worst-case
time and O(nm) storage. Copying takes O(nm) time and space. Queries
use a binary search and one pass over samples, O(nm) worst-case
time and O(m) scratch. At exact knots `value` takes O(log(n+1)+m).
Tests compare each coordinate to a scalar interpolator and check
analytic polynomial and nonpolynomial derivatives independently.

### Coordinate lanes

Use `value[width]` or `tangent[width]` to select width 1 (default),
2, 4 or 8. The constructor also stores n normalized signed doubles
when a single scale suffices. Require a time range at most 2⁹⁶,
adjacent spacings at least 2⁻⁹⁶, a weight exponent spread at most
96 and all nonzero coordinates in magnitude between 2⁻⁹⁶ and 2⁹⁶.
Except at exact knots, use this table only for queries separated
from all knots by at least 2⁻⁹⁶.

Then nonzero normalized weights have magnitude at least 2⁻⁹⁷
and at most one. Divided weights have magnitude between 2⁻¹⁹³
and 2⁹⁶. Choosing the nearest knot bounds |(xₚ−xᵢ)/(t−xᵢ)| by two
and |(t−xₚ)/(t−xᵢ)| by one. A coordinate difference has magnitude
at most 2⁹⁷. Even a machine-sized number of terms leaves ample
headroom for compensated accumulation. Coordinate lanes sum in
sample order and pad the last partial group with zeros. Other
queries use the scalar exponent-scaled path independent of width.
Tests compare these paths directly and require identical outputs
across widths for dimensions three and nine.
