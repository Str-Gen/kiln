# Gamma ratios and derivatives

Use these real Float64 functions when Γ(x) would overflow, when two
arguments are too close to subtract their logarithms accurately, or
when a derivative of log|Γ(x)| is needed. The APIs are exported by
`datastructures`. They do not form either of the two gamma values
when computing a ratio.

For example, `gamma_ratio(1e40, 1e40 + 0.5)` sees two identical
binary64 inputs and returns 1. Use `gamma_delta_ratio(1e40, 0.5)`
to preserve the half step. Its result is approximately 10⁻²⁰.

| Scalar call | Result | Arguments |
|---|---|---|
| [`signed_log_gamma(x)`](../examples/gamma_functions.mojo) | `SignedLogGamma(log_abs, sign)` with Float64 log\|Γ(x)\| and Int sign ±1 | x outside the nonpositive integers |
| `gamma_ratio(a,b)` | Γ(a)/Γ(b) | a,b positive |
| `log_gamma_ratio(a,b)` | log of the same ratio | a,b positive |
| `gamma_delta_ratio(a,d)` | Γ(a)/Γ(a+d), retaining d | a and a+d positive, d of either sign |
| `log_gamma_delta_ratio(a,d)` | log of the same ratio | a and a+d positive |
| [`digamma[P](x)`](../examples/digamma.mojo) | ψ(x) = d log\|Γ(x)\|/dx | x outside the nonpositive integers |
| [`trigamma[P](x)`](../examples/trigamma.mojo) | ψ′(x) | Same as digamma |
| [`polygamma[m,P](x)`](../examples/polygamma.mojo) | mth derivative of ψ, with m = 0 for ψ itself | Same as digamma, compile-time m in 0…16 |

Each name also has a `_many` form. Pass one borrowed span per
argument and receive an owned `List` of the scalar result type.
Binary calls pair elements by index and check equal lengths first.
Empty input gives an empty list. No operation retains an input,
mutates it or invalidates any view. Width defaults to 1. Select
1, 2, 4 or 8 with `signed_log_gamma_many[width]`, `gamma_ratio_many[width]`
and the other ratio variants, `digamma_many[width,P]`,
`trigamma_many[width,P]` or `polygamma_many[m,width,P]`.

The optional [`SeriesAccumulator`](series-summation.md) policy P
defaults to `CompensatedSeries`. A grouping step adds one positive
block of terms per active lane. Policies such as `PlainSeries` may
change rounding. Use independent lanes with a zero initial correction.
The implementation loads whole groups at scalar alignment. The last
short group repeats its first live input and writes only the live
prefix. No padding or aligned allocation is required from the caller.

## Errors and bounds

All inputs must be finite. An invalid invocation raises
`SpecialFunctionError`. The index is zero for a scalar and the
first bad position for a batch. No partial result escapes.

| Case | Condition |
|---|---|
| `length_mismatch()` | Unequal binary input lengths |
| `nonfinite_argument(i)` | A supplied input is infinite or NaN |
| `pole(i)` | A nonpositive integer, including either signed zero, for signed log gamma or a derivative |
| `domain(i)` | A nonpositive argument of a ratio, including a nonpositive shifted denominator argument |
| `overflow(i)` | A shifted argument or evaluated result is outside Float64, or the larger signed-result allocation exceeds addressable size |

Underflow can return a subnormal or zero. Use a logarithmic ratio
if the ratio itself may underflow or overflow. Like the pinned
stdlib, these are floating-point approximations. The branch for
a full group can differ from a scalar branch, and cancellation near
zeros can cost significant digits. No correctly rounded result or
uniform relative bound at a zero is promised.

Scalar operations use O(1) time and space at fixed order. With
constant work per lane in P, a batch of n values takes O(1+n)
worst-case time and owned output, with O(width) temporary storage.
The largest shift threshold is 21. At most three eight-step blocks
suffice for any positive input. Ratio reduction needs at most eight
single steps. The remaining loops have compile-time bounds.

## Scaling and recurrences

Mojo 1.3.0 provides `std.math.gamma` and `lgamma`. The native tests
compare their shared domain directly. Kiln adds the separate sign,
paired and offset-preserving ratios, checked batches and ψ family.
There is no public stdlib counterpart for the ψ functions in this
pin. See [the implementation](../src/datastructures/gamma_functions.mojo)
and [derivative kernel](../src/datastructures/_psi.mojo).

For x ≥ 8, write the main term of log Γ(x) as
(x−1/2)(log x−1) + log(2π)/2 − 1/2, then add ten terms of the
Stirling correction. This keeps the leading product finite whenever
the rearranged main term fits. For negative groups with x ≤ −1/2,
use Γ(x)Γ(1−x) = π/sin(πx), reducing the distance to the nearest
integer before multiplying by π. Between adjacent poles the sign
alternates. Mixed and small groups can use `lgamma`.

For ratios order the positive arguments as x ≤ x+d and reverse
the log sign if necessary. Preserve a supplied d even when x+d
rounds to x. If x < 8 and d > x/2, evaluate the separated logs by
shifting each small argument up eight units and removing its rising
product. Otherwise raise both together while x < 8. At step j the
factor removed from the ratio is 1+d/(x+j). Store the product
minus one with a fused update and recover the adjustment with
`log1p`. For the remaining logarithmic difference let r = d/x.
Its main part is

```text
−d log x − d (log1p(r)/r − 1) + (1/2 − d) log1p(r).
```

Use the limit for very small r and a divided difference of the
Stirling polynomial for the correction. For x ≥ 2³² and d ≤ 8
the first two terms of the large-x expansion
−d log x + d(1−d)/(2x) suffice. The next term is
d(d−1)(2d−1)/(12x²), at most 70/x² there in magnitude. For
an exact unit step the ordinary ratio reduces to a reciprocal or
a single argument. Halving a large exponent before exponentiation
and squaring afterward preserves both ends of the finite range.

A rounded logarithm cannot by itself decide whether a ratio fits.
Within 10⁻⁹ of 1024 log 2, recompute its difference from this
boundary using [two-term floating-point expansions](../src/datastructures/_float_pair.mojo).
For a positive argument below 32, shift up 32 steps, keeping
the first factor apart from the product to protect subnormals.
For an original numerator argument at least 2³² the offset
magnitude in this narrow band is below 33. Use the expansion
through the 1/x² term to avoid subtracting large logs. Scale
the small residual exponential by 2¹⁰²⁴ in two steps. The other
lanes continue to use the ordinary SIMD path.

For ψ and its derivatives, recurrence follows by differentiating
log Γ(x+1) = log x + log Γ(x). Each positive step adds
(−1)^(m+1) m!/x^(m+1) to the answer at x+1. Shift in blocks of
eight and combine pairs analytically at orders 0 and 1. With
p = x(x+1), the corresponding unsigned sums are (2x+1)/p and
(2p+1)/p². Divide before squaring to avoid premature underflow.
Apply the ten-term Euler–Maclaurin expansion at z ≥ 8 for m ≤ 1,
or z ≥ 8 + ⌈4m/5⌉ otherwise. At positive z the first omitted term
bounds the truncation error. For m ≥ 1, relative to the leading
(m−1)!/z^m, its magnitude is
|B₂₂| binom(m+21,22)/z²², at most 5.61×10⁻¹⁶ at these cutoffs.
This estimate excludes arithmetic rounding.

For groups in (0,4] at orders 0 and 1, shift into [4,5) and
evaluate a degree-19 Taylor polynomial about 9/2. For n ≥ 2,
the required reciprocal sums Sₙ = ∑(9/2+j)⁻ⁿ over j ≥ 0 are
computed at compile time from 32 terms and a power-sum tail.
At degree k ≥ 1 the ψ coefficient is (−1)^(k+1) Sₖ₊₁.
Differentiating gives the trigamma coefficients. Since
Sₙ ≤ a⁻ⁿ(1+a/(n−1)) at a = 9/2, the neglected series at
distance at most 1/2 is bounded by geometric tails with ratio
1/9, weighted by k+1 for trigamma. These are below 1.2×10⁻¹⁹
before coefficient and evaluation rounding. Evaluate the even
and odd parts independently using SIMD fused multiply-add.

For negative inputs set q = π cot(πx). The reflection identity
ψ(x) = ψ(1−x) − q and q′ = −(q²+π²) generate every needed
derivative. At compile time, start with q and repeatedly apply
(q²+π²)d/dq. The powers have one parity, so Horner evaluation
uses q² and at most one final factor q. Computing q from the
nearest integer or half integer preserves the zero at exact halves.

For |x| < 10⁻¹⁶ and a derivative magnitude near overflow, the
pole term m!/(−x)^(m+1) dominates. All remaining terms combined
are smaller than 10¹⁵ in absolute value, far below the spacing
at 10³⁰⁰. Recompute the power from the normalized significand
with product residuals, refine the quotient and restore the
exponent last. The [boundary tests](../tests/test_polygamma.mojo)
cover adjacent inputs on both sides of zero in all 17 orders.

The loop invariants and polynomial evaluation follow the reasoning
in CLRS, fourth edition, chapters 2 and 30. See
[the Boost protocol](references.md#gamma-family-panels) and
[accuracy and timings](e-series/review-wave18.md).
