# Digit expansions and multidimensional integration

## Exact expansion prefixes

[Digit implementation](../src/datastructures/series_expansion.mojo) · [Exact fractions](big-rational.md)

Expansions accept a finite Float64 or a borrowed `BigRational`.
The floating input denotes its exact binary value. A positive
`max_terms` (default 256) bounds emitted digits, including any
initial integer part. Check this first (`ExpansionError.invalid_budget`).
NaNs and infinities give `nonfinite_input`. No source is retained.
Storage grows with actual output, independent of the unused budget.

* `len(x)` is the positive number of stored digits. `x.is_exact()`
  means the remainder vanished, including on the last allowed digit.
* `x.digits()` borrows an immutable span of owned `BigInt` digits in
  generation order. Keep the owner in place for the whole borrow.
  These three queries take O(1). Copies own independent digit lists.
* `x.prefix(j)` returns a new reduced rational for the first j
  digits, or `invalid_prefix` unless 1 ≤ j ≤ len(x). `x.prefix()`
  uses all stored digits and is available even for a truncated series.

### Engel

[EngelExpansion](../examples/engel_expansion.mojo) requires x > 0
(`nonpositive` otherwise). For a positive remainder a/b, take
d = ⌈b/a⌉ and replace the remainder by d a/b − 1. If b = qa+r
and r > 0, the new numerator is a−r. Otherwise the digit is q
and the remainder is zero. Every nonzero numerator strictly
decreases with a fixed denominator. Hence the digits never decrease
and a reduced rational with initial numerator A terminates in at
most A digits with enough budget. Above one, the initial ones
actually count out the integer part. A large input can therefore
exhaust a practical budget even at fixed floating precision.

Inverting each step gives x = (1 + remainder)/d. Starting at the
back with zero remainder reconstructs the sum of the reciprocals
of the successive cumulative products. For example, 7/12 produces
(2,6) since 1/2 + 1/(2·6) = 7/12. The prefix is a lower bound,
strict until completion. The omitted tail equals the last remainder
divided by the product of the emitted digits.

### Lüroth

[LurothExpansion](../examples/luroth_expansion.mojo) accepts either
sign, including zero. The first digit m = ⌊x⌋ counts toward the cap
and leaves a proper fraction r in [0,1). Stop at zero. Otherwise
choose the unique positive integer d with 1/(d+1) ≤ r < 1/d.
The next remainder is d((d+1)r−1), again in [0,1). At r = 1/n
this emits n−1 and terminates. For r = a/b, dividing b by a
gives both d and the next numerator. If b = qa+s with s > 0,
then d = q and the numerator becomes q(a−s). With s = 0 choose
q−1 and finish.

The inverse step maps a tail t to (d+t)/(d(d+1)). Therefore
`x.cylinder(j)` returns two owned rationals (lo,hi) bounding the
half-open interval of real inputs with those j initial digits.
Require the same valid j as `prefix(j)`. Its lower endpoint is
the prefix. The width is the reciprocal of the product of d(d+1)
over the fractional digits alone. The integer-only interval is
[m,m+1). The upper endpoint uses the same unreduced denominator
with one added to the numerator. The method is available only
for Lüroth expansions.

For 2/5 the fractional remainder repeats forever with digit 2.
Exhaustion returns the stored prefix and a false completion flag.
For finite binary64 inputs, each step multiplies the fractional
part by the even integer d(d+1) and subtracts an integer. It thus
removes at least one factor of two from the reduced denominator
until termination. A cap of 1,075 suffices even for the negative
least subnormal, whose floor is −1.

### Work and storage

For input magnitudes of at most W 32-bit words and k stored digits,
each step uses bounded-size division, subtraction and, for Lüroth,
multiplication. The Engel digits are at most max(1,b). The Lüroth
fractional digits are less than b and numerators stay below b. Allow O(k W²) time, O(W) scratch
and O(k W) result space. For binary64, W is bounded so this is
linear in actual output. Copying needs O(k W) time and space.
For a prefix of j terms, reverse substitution uses O(j M²) work
and O(M) scratch for M words in the largest intermediate. Add one
[final reduction](big-rational.md) and O(M) result space. Products
can require O(j W) words even for a small reduced result. Cylinder
queries have the same bounds with two final reductions.

When the post-floor numerator magnitude and denominator fit UInt64,
use the same recurrences directly in words. The new numerator cannot
overflow since q(a−s) ≤ qa ≤ b, and a quotient increment requires
a nonzero remainder. During reconstruction fold a suffix in words,
checking products in UInt128 before narrowing. If the denominator
factor qd already exceeds UInt64, switch before multiplying it by
d+1. Otherwise even that second product fits UInt128. Resume at
the same unprocessed digit with arbitrary precision as needed.

## Unit-square cubature

[`integrate_unit_square(f)`](../examples/unit_square.mojo) integrates
a bounded binary64 function over [0,1]² with respect to area. The
[implementation](../src/datastructures/unit_square.mojo) returns
a [QuadratureResult](quadrature.md) with value, heuristic error,
number of evaluated points, number of complete levels and status.
The scalar callback receives x and y. It is borrowed for this call.
A nonfinite result raises `QuadratureError.nonfinite_evaluation`
immediately. Earlier effects remain visible.

Level ℓ, from 1 through 7, uses n = 2^ℓ and all pairs of interior
coordinates xⱼ = sin²(jπ/(2n)) for 1 ≤ j < n. The 1D weights are

    wⱼ = (2/n) sin(θⱼ) ∑ sin(k θⱼ)/k,
    θⱼ = jπ/n,  k = 1, 3, …, n−1.

This is Fejér's second rule. The Chebyshev polynomials of the
second kind evaluated at cos θ are sin(kθ)/sin θ for degree k−1.
Their integrals after the affine map are 1/k for odd k and zero
otherwise. Discrete sine orthogonality on the n−1 angles gives
these weights for degrees through n−2. Symmetry covers the odd
degree n−1. The first h odd sine terms sum to
sin²(hθ)/sin θ ≥ 0. Weighting them by strictly decreasing
reciprocals gives a positive sum by summation by parts. The
tensor rule integrates polynomials of degree at most n−1 in
each coordinate in exact arithmetic.

Tabulate the coordinates and weights at compile time. Reflect
both axes to use identical weights at opposite points. Every
old node moves to twice its one-based index. Relocate the cached
values backwards before evaluating new nodes in ascending x then
y order. Never repeat a point. The product of two axis weights is
rounded to binary64. Accumulate its products with sampled values
exactly using the library's signed bins. Divide the rounded total
by the compensated weight sum and clip to the sampled range to
preserve the convex hull, including near overflow.

`integrate_unit_square[width](f)` accepts a `SIMDSquareIntegrand`.
Implement `evaluate[w](x,y)` for the chosen width and width one
using independent, side-effect-free lanes. Width may be 1 (default),
2, 4 or 8. Group new points within one row and evaluate tails
at width one. No fabricated or padded points consume budget.
Stop on the first group with a nonfinite result.

### Stopping and cost

Require finite nonnegative `absolute_tolerance` and
`relative_tolerance` (defaults 10⁻¹²), at least one positive,
relative at most one. Check this before the nonnegative
`max_evaluations` (default 16,129) and `max_levels` in 1…7
(default 7). Violations give `invalid_tolerance` or `invalid_budget`
without calls. Only start a level if its full (n−1)² cumulative
points fit. With no completed level return zero and infinite error.

From the second level use the larger of the change in estimates
and 8ε times the largest sampled magnitude, ε = 2⁻⁵². Require two
successive errors within max(absolute, relative · |value|) for
`converged`. With only zero observations return `sampled_zero`
and infinite error at this stop. A single level has infinite error.
Report `resolution_limit` if the roundoff floor alone prevents
meeting the tolerance at level seven, otherwise `exhausted` on
reaching a limit without convergence. The estimate can miss narrow
features and underestimate the actual error, especially at jumps.

For N evaluated points, cache size is O(1+N). Each level works
over its own grid a constant number of times. Grid sizes grow
at least geometrically, so total work is O(1+N) plus integrand
costs. There are exactly N scalar calls or N evaluated SIMD lanes.

## Fixed-budget box integration

`monte_carlo_box(f, lower, upper, engine, samples=n)` takes two
`Array[Float64, d]` bounds and borrows a callable on a point of the
same type. The compile-time dimension is positive and at most
`Int.max // 4096` to leave room for scale exponents. The mutable
`RandomWordEngine` stays with the caller. No arguments are retained.

First require n ≥ 2 (`QuadratureError.invalid_budget`). In axis
order require finite bounds (`nonfinite_input`) and lower ≤ upper
(`invalid_scale`). Any zero width on a valid box returns a
`MonteCarloEstimate` of three zeros without draws or callbacks.
Otherwise sample one point at a time, consuming one 52-bit open
midpoint per axis in index order as in [law sampling](law-sampling.md).
Interpolate by a fused multiply-add from the nearer endpoint, halving
both endpoints if their difference overflows. Rounding can reach an
endpoint. Stop at the first nonfinite observation
(`nonfinite_evaluation`). A nonfinite final estimate or standard error
raises `arithmetic_failure`. All draws and calls up to failure stand.

For each binary64 observation write yᵢ = Iᵢ 2⁻¹⁰⁷⁴. Maintain the
exact sums S = ΣIᵢ and Q = ΣIᵢ² in 37 and 72 signed base-2⁶⁰ bins
respectively. Each addend contributes at most 60 bits per bin,
so even an Int-sized count leaves carry room in Int128. The largest
magnitude Iᵢ needs 2,098 bits, so both totals fit their arrays.
At the end compute Δ = nQ − S² with integers. This equals
Σᵢ<ⱼ(Iᵢ−Iⱼ)², ensuring nonnegative variance even at huge offsets.

Accumulate the volume V in axis order with binary64 precision
and a separate exponent, allowing intermediate width or product
exponents outside the binary64 range. Relative to this rounded V
and the actual observations, round the two answers once to nearest
with ties to even, retaining the sign of a negative mean that
underflows. Exact cancellation gives positive zero.

- `value` is V 2⁻¹⁰⁷⁴ S/n.
- `standard_error` is V 2⁻¹⁰⁷⁴ √(Δ/(n²(n−1))).
- `evaluations` equals n.

For the root, scale the squared rational to include a guard bit
at the target spacing. Integer square root of the integer quotient
preserves the floor of the exact root. A nonzero remainder from
either operation distinguishes values above a midpoint from ties.
This avoids rounding variance before taking the square root.

The standard error assumes independent uniform points and finite
variance. It does not account for discretization bias or guarantee
that rare features are sampled. The pinned stdlib supplies arrays,
FMA and floating-point primitives. Kiln supplies engine injection,
exact moments and the fixed budget. The box uses O(d) scratch plus
bounded integer temporaries for fixed Float64 and Int. Expected
work is O(nd) plus calls under uniform words. Rejection sampling
has no finite worst-case draw bound on arbitrary streams. Ordered
scalar draws preserve callback effects and the stream position
even on failure.
