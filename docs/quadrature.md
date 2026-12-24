# Numerical integration

For adaptive finite intervals, Gaussian weights, whole-line grids and
oscillatory half-line transforms see the [additional rules](integration.md).

See [the native module](../src/datastructures/quadrature.mojo),
[examples](../examples/quadrature.mojo) and [independent tests](../tests/test_quadrature.mojo).
Run `pixi run example-quadrature` and `pixi run test-quadrature`.
Use binary64 with gradual underflow, round to nearest with ties to
even, `--fp-mode contract=off` and explicit fused operations. The
pinned stdlib supplies scalar math and array operations. No
corresponding integration API was found in its math or algorithm
modules. All four scalar rules use bounded local storage. They retain
no references. `QuadratureError` reports invalid samples, arguments
and arithmetic failures.

The [driver](../benchmarks/quadrature.mojo) uses the [clean package
protocol](horizon.md#verification-method). Report median ns per
integral (MAD) on CPU 3 over seven batches after two warmup batches.
Prepare inputs outside timing. Check every fixture and consume each
result. Raw comparisons use the [separate executables](references.md#c41--sampled-trapezoids).
Conditioning and accuracy statements below concern the specified
domains. Timing checksums have lower precision than accuracy checks.

## C41 · Composite trapezoids

`composite_trapezoid(x, values)` borrows two equal-length finite
spans, which may alias. Neither changes, even on failure. Empty
and single-point paths give zero. Each panel integrates the affine
interpolant with its signed width. Equal abscissas permit jumps
with zero area. Descending and backtracking paths preserve orientation.

### Exact summation and rounding

For n≥2 expand each (xᵢ₊₁−xᵢ)(yᵢ+yᵢ₊₁). The diagonal terms
telescope, leaving twice the area as

    xₙ₋₁ yₙ₋₁ − x₀ y₀ + Σ (xᵢ₊₁ yᵢ − xᵢ yᵢ₊₁).

Each input is a signed integer below 2²⁰⁹⁸ in magnitude times
2⁻¹⁰⁷⁴. Accumulate the area in units of 2⁻²¹⁴⁹, accounting for
the division by two. Each product has at most 106 significand
bits. Place it in at most three consecutive base-2⁶⁰ digits,
taking the top piece from the unshifted product. With 2n<2⁶⁴
products, each signed 128-bit bin has magnitude below 2¹²⁴
before carrying. The incoming carry is below 2⁶⁵, still safe.
The total magnitude is below 2⁴²⁶⁰. Use 72 bins including a sign
bin, 1,152 bytes in all. Carry with arithmetic right shifts.
For a negative sum negate the digits and carry again. This gives
the exact nonnegative magnitude without cancellation loss.

Let b be the zero-based top bit of a nonzero magnitude. Reject
b>3172. Otherwise discard s=max(1075,b−52) low bits. This keeps
53 significant bits or the representable subnormal grid. Use the
highest discarded bit, lower sticky bits and parity to round the
remaining integer q. The binary64 magnitude encoding is
q+(s−1075)×2⁵², including a possible carry across an exponent
boundary. Reject an encoding reaching infinity. Apply the sign
last, with +0 for exact cancellation. This is a single final
rounding. The worst-case time is O(n+1) and scratch is O(1)
at fixed Float64 and Int widths.

### Checks

Integer path models exercise lengths 0…257, both directions, jumps
and nonmonotone paths. Test affine exactness and x² on [0,1] with
1 through 4,096 equal panels by powers of two. Summing the squares
gives trapezoid error 1/(6n²), quartered by doubling n. The checks
allow 10⁻¹⁶ absolute for the error and 4×10⁻¹⁶ for the ratio
identity after subtracting the rounded 1/3. Extreme cases cover
subnormal ties, cancellation of overflowing products, final overflow
and rounding halfway to adjacent normal values.

The 4,642 external results matched exactly on each host. The
15 paired timing groups compare with the Multiprecision adapter
for the same once-rounded answer. Clearing and normalizing bins
costs time even for a single panel. The adapter won on Intel
for the first two small paths. At 65,537 samples the fixed bins
had lower medians in all three modes on both CPUs. These figures
do not characterize the cost of adaptive integration.

| Fixture | Intel native | Intel adapter | AMD native | AMD adapter |
|---|---:|---:|---:|---:|
| Irregular 2 | 444 (0.54) | 307 (0.67) | 124 (0.059) | 356 (1.4) |
| Backtrack 2 | 323 (0.75) | 305 (0.1) | 86.5 (0.02) | 351 (1.1) |
| Cancellation 2 | 313 (0.47) | 424 (1.9) | 83.5 (0.041) | 491 (0.55) |
| Irregular 65,537 | 7.85e+05 (9.1e+02) | 2.96e+07 (2.6e+04) | 7.28e+05 (1.1e+03) | 1.58e+07 (2.2e+04) |
| Backtrack 65,537 | 7.9e+05 (5.5e+03) | 3.17e+07 (3.1e+04) | 7.28e+05 (2.5e+02) | 1.68e+07 (9.5e+03) |
| Cancellation 65,537 | 7.85e+05 (1.9e+03) | 2.49e+07 (2.4e+04) | 7.28e+05 (4.4e+02) | 1.34e+07 (1.4e+04) |

## C42 · Gauss–Legendre integration

`gauss_legendre[k](f, a, b)` accepts integer orders 1 through 16
at compile time. Require finite endpoints. Equal bounds return +0
without calling f. Otherwise take k samples in increasing coordinate
order on the sorted interval, then reverse the result sign for a>b.
Rounding can repeat points or reach an endpoint. Reject the first
nonfinite evaluation immediately and raise on final overflow.
The callback is borrowed only for the call. Its effects persist
on failure. There is no tolerance or automatic refinement.

In exact arithmetic let Pₖ be the Legendre polynomial normalized by
Pₖ(1)=1. Orthogonality to all lower degrees follows by integrating
Rodrigues' formula by parts k times, since (x²−1)ᵏ vanishes to
order k at both ends. This also forces k distinct interior sign
changes. Otherwise multiplying by the polynomial with those sign
changes would contradict orthogonality. Take these roots as nodes
and integrate their Lagrange basis for the weights. This integrates
all polynomials of degree less than k. Dividing a polynomial of
degree at most 2k−1 by Pₖ leaves a remainder below degree k and a
multiple of Pₖ that contributes zero both to the rule and to the
integral. The rule therefore integrates the full polynomial.

For a root z, the Legendre reproducing kernel through degree k−1 is

    K(x,z) = Σ (2j+1)Pⱼ(x)Pⱼ(z)/2
           = k Pₖ₋₁(z) Pₖ(x) / (2(x−z)).

The second equality telescopes by the three-term recurrence. Only
the constant term contributes to its integral, giving one. Divide
by K(z,z) to get the corresponding Lagrange basis. Using
k Pₖ₋₁(z)=(1−z²)P′ₖ(z) gives the weight
2/((1−z²)P′ₖ(z)²), positive at every root.

Generate a symmetric table at compile time. Start positive roots
at cos(π(i+3/4)/(k+1/2)), use eight Newton steps with the polynomial
recurrence and its derivative, and set an odd center to zero.
Compile-time work is O(k²), with 2k read-only Float64 coefficients.
Only the tested orders are exposed. A compile probe also rejected
orders 0 and 17. Runtime work is O(k) plus k callbacks with k local
sample values. Map from the nearer endpoint by fused multiplication,
halving both endpoints before subtraction if the width overflows.
Scale observations by their peak and compensate the weighted sum
and weight sum. Clamp the normalized mean to [−1,1] and restore
the peak and width. A widely separated scale or severe cancellation
can erase a small contribution.

Check every moment through degree 2k−1 on [−1,1] and [0,1] with
absolute budgets 6×10⁻¹⁵ and 5×10⁻¹⁵ for the coefficient and
evaluation rounding, including reversal and symmetry. Demonstrate
failure at degree 2k for k=1,2. Check callback counts and failure
at every position of the eight-point rule. For exponential timing
fixtures the degree 2k−1 Taylor remainder about the midpoint on an
interval of width w is bounded above by exp(b)(w/2)²ᵏ/(2k)!.
Multiply by 2w for the integral and positive-weight rule together,
then allow 2×10⁻¹⁴ for roundoff.

Both hosts passed all 2,592 [Boost comparisons](references.md#c42--gausslegendre-rules).
The largest absolute difference was below 2.67×10⁻¹⁵, with a maximum
scaled difference below 6.03×10⁻¹⁶. Median ns per integration
(MAD) for all eight groups follow the common seven-repeat protocol.
Boost was faster in each. The native timings include checks,
peak normalization and compensated sums.

| Fixture | Intel native | Intel Boost | AMD native | AMD Boost |
|---|---:|---:|---:|---:|
| Quadratic, 2 | 9.75 (0.00073) | 8.11 (0.012) | 12 (0.0043) | 9.75 (0.0092) |
| Exp, 2 | 18.6 (0.0079) | 12.5 (0.0039) | 22.9 (0.0086) | 14.2 (0.017) |
| Quadratic, 4 | 15.6 (0.0094) | 12.3 (0.0048) | 24 (0.0061) | 14.8 (0.024) |
| Exp, 4 | 33.1 (0.024) | 19.4 (0.014) | 45.5 (0.046) | 25.7 (0.033) |
| Quadratic, 8 | 32.5 (0.012) | 21.1 (0.0042) | 47.3 (0.14) | 29.5 (0.0049) |
| Exp, 8 | 58.1 (0.092) | 35.3 (0.021) | 87.9 (0.13) | 47.2 (0.34) |
| Quadratic, 16 | 58.6 (0.01) | 38.7 (0.0059) | 89 (0.019) | 50.3 (0.0054) |
| Exp, 16 | 99.2 (0.051) | 63.6 (0.0083) | 182 (0.063) | 83 (0.079) |

## C43 · Finite double-exponential integration

`tanh_sinh(f,a,b)` samples the open interval between finite endpoints
of finite separation. Reverse bounds reverse the sign. Equal endpoints
give zero with no calls. `tanh_sinh_distances(f,a,b)` instead passes
the two positive distances to the lower and upper endpoints in that
order, even on reversed intervals. This preserves the small argument
in functions such as 1/√(1−x) near one. All callbacks are borrowed.
Their side effects persist even after a failure or incomplete grid.
Use a deterministic integrand for numerical comparisons.

### Transformation

Set u=π sinh(t), q=exp(−|u|) and δ=q/(1+q). For width w, take a
distance wδ from the lower endpoint at t≤0 or from the upper at t>0.
This parameterizes the interval by the logistic function of u.
Its derivative is wπ cosh(t)δ/(1+q). Form the nearer distance by
multiplication, never as the difference of nearly equal coordinates.
For the one-argument callback use a fused coordinate and skip any
rounded endpoint. In the two-argument form skip a zero distance.
The transformed derivative decays doubly exponentially. For example
with a singularity d⁻ᵖ in the distance d, p<1, the transformed
integrand behaves as a constant times cosh(t)d¹⁻ᵖ near the end.

### Bounded adaptive rules

Require finite absolute and relative tolerances, both nonnegative,
at least one positive and relative at most one. Each defaults to
10⁻¹². Require a nonnegative callback budget, default 24,577.
Stop immediately on a nonfinite evaluation or overflowing estimate.
`QuadratureResult` owns the last complete value, an error indicator,
the total number of evaluations, completed levels and a status.

Use composite trapezoids on [−6,6] with h=2⁻ˡ for levels l=0…17.
The original nodes at ±6 keep half weights. Every old node is now
even, so add only odd nodes to the retained *unscaled* weighted sum
in increasing t within each level. Multiply by h when forming the
estimate. No nodes need to be retained. At level l at most
12×2ˡ+1 evaluations have been used in total, capped by the budget.
Time is linear in visited nodes plus callback work, at most
1,572,865 nodes. Use constant scratch. For l≤5, look up δ and
the normalized derivative at |t|=i/32 in a shared 3,088-byte
compile-time table. Use direct evaluation at later levels.

Use `frexp` on weights and samples. Maintain a compensated signed sum
and an absolute sum scaled by the largest product exponent. Rescale
when that exponent increases. Terms more than 1,022 powers down may
vanish. Restore the interval scale and h through exponent adjustment
with a single rounding into subnormal range. Even a coarse estimate
can overflow while the target integral is representable.

* **Converged** requires l≥3 and two successive changes within
  max(absolute tolerance, relative tolerance × |current value|),
  each using its own current estimate. Also require the current
  rounding and omitted-tail indicators below or at that target.
* **Exhausted** indicates insufficient budget or refinement levels.
  Count every attempted sample, but report only the previous complete
  level after partial refinement. Return value zero before the first
  full level and infinite error before two, except on empty intervals.
* **Resolution limit** records no representable interior sample on the
  initial grid or a rounding indicator above target at l≥8.
  Use 2⁻⁴⁹ times integrated absolute contributions, eight binary64
  epsilons to account for transformed factors and summation.
* **Unresolved tail** at l≥8 indicates a large estimated contribution
  beyond the effective endpoints. Sum 4d|f| at the furthest evaluated
  node on each side. This corresponds to the integral of a local d⁻ᵖ
  power with p=3/4. It can underestimate slower decay.

Take the maximum of the last change and the two indicators for
`error_estimate`. These are stopping heuristics. Neither the finite
cutoff nor agreement across nested grids can certify integrability,
detect a missed narrow peak or bound the true error in general.

### Checks

For b=2ⁱ from i=−16 through 16 use exact integrals of 1/√x,
log(x), log(b−x) and 1/√(x(b−x)) on [0,b], including reversals.
The last integral is π by x=b sin²(t). Also check √x log(x)
against −4/9 on [0,1]. Allow four times the requested scale for
the heuristic stop and floating evaluation. Verify actual calls
at every budget 0…49, partial levels, coefficient generation,
first nonfinite results, an adjacent-endpoint interval, roundoff
and clipping of the unary right singularity.

Both hosts passed 3,072 [comparisons](references.md#c43--finite-double-exponential-integration)
with maximum absolute difference below 4.91×10⁻¹³ and scaled
difference below 4.37×10⁻¹⁴. Here are representative timings
for the prepared native rule and Boost. Computing native coefficients
during each call cost 1.48 to 2.61 times as much as reuse across
the 12 groups per host. Boost was faster in every group. Sample
counts and refinement criteria differ, and timings at different
tolerances can vary with CPU frequency as well as work.

| Fixture | Intel native | Intel Boost | AMD native | AMD Boost |
|---|---:|---:|---:|---:|
| Root, 10⁻⁶ | 2.05e+03 (1.8) | 190 (0.36) | 1.49e+03 (0.7) | 183 (0.31) |
| Log, 10⁻⁶ | 8.16e+03 (3.6) | 273 (0.21) | 4.9e+03 (2) | 279 (0.039) |
| Beta, 10⁻¹⁰ | 5.78e+03 (3) | 234 (0.23) | 3.53e+03 (2.8) | 259 (0) |
| Smooth, 10⁻¹⁰ | 1.15e+04 (2.7) | 343 (1.3) | 5.37e+03 (1.1) | 361 (0.2) |
| Log, 10⁻¹³ | 7.39e+03 (12) | 457 (0.29) | 9.76e+03 (2.9) | 490 (0.36) |
| Beta, 10⁻¹³ | 2.6e+03 (0.25) | 234 (0.14) | 3.53e+03 (1.3) | 259 (0.039) |

## C44 · Semi-infinite integration

`exp_sinh(f,a)` integrates from a finite bound a (default zero)
to +∞. Set `to_left=True` to integrate from −∞ to a. With a
positive finite `scale` s (default one), take

    d = s exp((π/2) sinh(t)),    x = a ± d.

Use the minus sign for the left ray. Its coordinate order reverses
the orientation of the parameter integral. Both cases therefore
use positive weights (π/2) cosh(t)d. Treat s as an overall factor
during accumulation. Use a signed-coordinate table of 385 pairs
(6,160 read-only bytes) through refinement level five. The closest
and furthest theoretical distances are about 2.5×10⁻¹³⁸s and
4.04×10¹³⁷s. These are finite limits even after refinement.

Use [C43's budget and stopping rules](#bounded-adaptive-rules),
including validation, levels, nonfinite errors, O(1) scratch,
callback ownership and no rollback of side effects. If adding
the signed scale to a leaves it unchanged, return a resolution
limit before calling f. Skip other locations that round to a.
Raise on overflowing distances and coordinates. An integrable
function can fail when evaluated naively at distant nodes. For
example, x³ overflows before multiplying by exp(−x) at the upper
cutoff. First multiply x by exp(−x), then by x twice more.

### Decay and limits

Write g=d|f(x)|, the absolute contribution per unit of log d.
When the nodes at |t|=5 and 6 are both available, estimate the
power of decay p from log(g₅/g₆) divided by the log-distance
separation. For g₆>0 a nonpositive drop makes the tail indicator
infinite. Otherwise use max(4g₆,2g₆/p) for positive p, or zero
when g₆=0. If g were a pure decaying power, integrating it in
log distance would give g₆/p. At a clipped finite endpoint retain
C43's indicator from the last representable sample. This heuristic
cannot exclude delayed peaks, stalled decay or a divergent tail.

Tests integrate exp(−rx) for three rates, both directions, shifted
origins, rational tails and gamma integrals with known answers.
Check scaling factors through 2⁻⁴⁸⁰ and 2⁴⁸⁰ and callback counts
across budget boundaries. On 24 doubling intervals verify bounded
integrals of the constant and harmonic functions against width
and log 2 respectively. Their positive contributions never become
summable. Neither full ray passes the convergence test. Also reject
a 1/x singularity at the finite end. Conversely (1+x)⁻¹·⁰² has
integral 50, yet the part beyond the sampled range exceeds a
4×10⁻⁴ relative target. The test requires an unresolved tail
there and checks that its indicator covers the missing mass.

Of 3,072 [pairs](references.md#c44--semi-infinite-integration) on
each host, 67 exceeded the fixed 5×10⁻¹² scaled difference target.
All 67 were at requested tolerance 10⁻⁶. The maximum relative errors
against analytic answers there were below 5.83×10⁻⁹ for Boost and
3.12×10⁻¹² for Kiln. Both met each requested tolerance. The largest
scaled difference between native results and the refined 10⁻¹³
Boost reference was below 3.12×10⁻¹². Treat fixed-threshold agreement
at matched loose settings as partial. On these inputs native direct
coefficients cost 1.38 to 2.71 times as much as reuse. All 12 paired
timing groups per host favored Boost. Selected medians follow.

| Fixture | Intel native | Intel Boost | AMD native | AMD Boost |
|---|---:|---:|---:|---:|
| Exp, 10⁻⁶ | 1.29e+04 (7.1) | 717 (10) | 6.52e+03 (2.4) | 395 (0.16) |
| Gamma, 10⁻⁶ | 1.3e+04 (19) | 880 (0.41) | 6.42e+03 (0.74) | 486 (0.62) |
| Rational, 10⁻¹⁰ | 4.99e+03 (4.1) | 285 (0.43) | 2.8e+03 (1.8) | 150 (0.31) |
| Left, 10⁻¹⁰ | 3.43e+04 (1.1e+02) | 1.44e+03 (6) | 1.65e+04 (7.7) | 751 (0.11) |
| Exp, 10⁻¹³ | 4.36e+04 (2.8e+02) | 1.48e+03 (5.2) | 2.1e+04 (5.2) | 762 (1.7) |
| Gamma, 10⁻¹³ | 4.5e+04 (2.1e+02) | 1.92e+03 (3.8) | 2.13e+04 (4.6) | 1.01e+03 (2.8) |

### All-zero samples on a nonempty domain

A cross-component check exposed two false convergence reports on
nonzero integrals with unobserved support. At the regular convergence
test, if **all** evaluations were zero, both adaptive rules now
return `sampled_zero`, a zero estimate and infinite error. This
applies even to an identically zero function. A positive absolute
sum distinguishes signed cancellation. Empty finite intervals
still converge with no calls. Earlier exhaustion retains priority.

The [wave 12 review](horizon.md#wave-12-numerical-review) records
the pulse and density examples. Partition around known features
or supply a meaningful scale. This check addresses a specific
ambiguity. Nonzero samples still cannot rule out missed mass.
