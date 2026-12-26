# Model checks

The [sample statistics](sample-statistics.md) describe a sample and
the [inference tests](inference.md) report p-values. Here the results
are fitted coefficients, measures of dependence, a goodness-of-fit
statistic and signal measurements. Each operation borrows finite
Float64 spans without mutation or retention. Two input spans may
overlap. The results are owned values. Choose width 1 (the default),
2, 4 or 8 at compile time. Groups read only live elements with scalar
alignment. A partial final group can run on the scalar path.

```mojo
from datastructures import (
    NormalDistribution,
    anderson_darling_normal,
    chatterjee_correlation,
    crest_factor,
    linear_regression,
    oracle_snr,
)


def main() raises:
    var t: List[Float64] = [0, 1, 2, 3, 4]
    var expected: List[Float64] = [2, 5, 8, 11, 14]
    var observed: List[Float64] = [2.25, 4.75, 8, 11.25, 13.75]
    var fit = linear_regression[4](t, observed)
    print(fit.predict(5), fit.r_squared)
    print(chatterjee_correlation[4](t, observed))
    print(anderson_darling_normal[4](observed, NormalDistribution(8, 5)))
    print(oracle_snr[4](expected, observed).decibels)
    print(crest_factor[4](observed))
```

All failures use `StatisticsError`. A pair of different lengths
raises `length_mismatch`. Too few observations raise
`insufficient_samples`, and a NaN or infinity raises `nonfinite_input`.
See individual sections for domain restrictions. Products and sums in
the formulas denote real arithmetic. Floating-point results may differ
by rounding across reduction orders.

## E065 · Linear regression

[`linear_regression[w](x,y)`](../src/datastructures/linear_regression.mojo)
minimizes the sum of squared residuals in y for a line a+bx.
Require n ≥ 2 and a nonconstant x. Constant x raises
`constant_sample`. The returned `LinearFit` exposes `intercept`,
`slope` and `r_squared`. A constant y produces its value as intercept,
zero slope and score one. For a varying y the score lies in [0,1].
A score of one describes the sample, with no guarantee for extrapolation.

- `fit.predict(t)` computes the rounded coefficients' fused multiply-add
  in constant time and space. Require a finite t.
- A nonfinite coefficient or prediction raises `arithmetic_overflow`.
  Very small coefficients can round to zero. A prediction from rounded
  coefficients can differ from evaluation before rounding.

Let X and Y be the centered observations, U = ΣX², V = ΣY² and
C = ΣXY. Minimizing over a gives a = mean(y) − b mean(x).
The remaining quadratic V−2bC+b²U has a unique minimum at b = C/U
because U > 0. For V > 0 the explained fraction is C²/(UV), bounded
by one by Cauchy–Schwarz. This is the two-column least-squares
problem in CLRS, fourth edition, section 28.3.

Compute U,V,C together on bounded deviations from the shared
[midrange representation](sample-statistics.md). Compensate each
lane, merge both accumulator parts, and restore the radius ratio
using separate binary exponents. Refine if a coefficient leaves the
finite range, the slope is subnormal or zero, or the estimated
covariance or intercept loses about ten bits to cancellation. The
refinement forms five sums with the [exact product accumulator](../src/datastructures/_exact_products.mojo)
and converts its base-2⁶⁰ digits to the [dyadic arithmetic](../src/datastructures/_root_dyadic.mojo)
shared with real-root isolation. Write Sₓ = Σx, Sₓᵧ = Σxy and similarly
for the other sums. The determinants

```text
Dₓ = nSₓₓ − Sₓ²         Dᵧ = nSᵧᵧ − Sᵧ²
B  = nSₓᵧ − SₓSᵧ        A  = SᵧSₓₓ − SₓSₓᵧ
```

give b = B/Dₓ, a = A/Dₓ and R² = B²/(DₓDᵧ). Cancellation happens
before converting the leading two words for each division. The
quotients remain floating-point approximations. The cost is O(n)
time and bounded auxiliary memory. On a 64-bit target the span holds
fewer than 2⁶⁰ values. A product needs at most 4,196 bits in units of
2⁻²¹⁴⁸, so the 72 signed bins have space for each sum. A fixed number
of products and differences of these bounded integers uses bounded
storage, including the temporary word lists.

[Example](../examples/linear_regression.mojo) · [Tests](../tests/test_linear_regression.mojo)

## E066 · Directional rank dependence

[`chatterjee_correlation[w](x,y)`](../src/datastructures/chatterjee.mojo)
measures how y depends on x. Swapping the arguments changes the
question. Require n ≥ 2 and nonconstant y. Keep encounter order for
equal x values. The same multiset in a different order within ties
can yield another value. Constant y raises `constant_sample`.

After stable ordering by x, let rᵢ count responses ≤ yᵢ and ℓᵢ count
responses ≥ yᵢ. A tied block [a,b) in ascending response order has
r = b and ℓ = n−a. Use

```text
ξ = 1 − n Σ |rᵢ₊₁ − rᵢ| / (2 Σ ℓᵢ(n−ℓᵢ)).
```

A nonconstant response gives a positive denominator. For distinct
responses the multiplier of the jump sum reduces to 3/(n²−1).
Accumulate that sum in widened integers, merging each group before
the horizontal sum can exceed Int.max. Negative values are possible
on finite samples.

`chatterjee_correlation_mnn[w](x,y,M)` requires distinct responses
and 1 ≤ M ≤ n, raising `tied_sample` or `invalid_neighbors` otherwise.
For right neighbors j = 1…M let k(i,j) = i+j if i+j < n and i
otherwise. Let T be the sum of the smaller rank of i and k(i,j) over all
such pairs. The result is

```text
6T / ((n+1) M (n + (M+1)/4)) − 2.
```

- For M < 32 accumulate the minimum of two shifted rank vectors
  for each lag, then the repeated endpoint contributions. The
  total is below 31n² and fits UInt128.
- For larger M visit positions by decreasing response rank. Active
  bits identify exactly the larger ranks. Count these positions
  within M steps on either side, multiply by the current rank and
  activate its position. Every pair is counted once, at its smaller
  endpoint. Add max(0,M−(n−1−i)) copies of rᵢ for the missing right
  neighbors. A compensated Float64 sum permits totals beyond UInt128.
- Mask the boundary words. At M ≤ 1024, at most 32 complete words
  remain, so sum their SIMD population counts directly. For larger
  M a [Fenwick tree](fenwick-tree.md) stores counts by word.
  A point update and two prefix sums cost O(log(n+1)).

Stable position ordering is shared with [Spearman](sample-statistics.md#c32--spearman-rank-correlation).
Finite binary64 values map to UInt64 by subtracting a negative
magnitude from 2⁶³ or adding a positive magnitude to it. Both signed
zeros map to the same key. Sort the low half then the high half with
the stable [integer sorter](integer-sort.md). Stability preserves the
low-half order and the encounter order of identical keys. Use the
stdlib stable comparison sort for fewer than 256 items, below one
byte histogram's bucket count. Skip sorting an already ordered
coordinate. See CLRS, fourth edition, sections 2.3 and 8.3.

Time for fixed keys is O(n) for ordinary ξ and for M ≤ 1024,
including sorting. The large-window bound is O(n log(n+1)).
All paths need O(n) auxiliary space.

[Example](../examples/chatterjee.mojo) · [Tests](../tests/test_chatterjee.mojo)

## E067 · Normal goodness of fit

[`anderson_darling_normal[w](data)`](../src/datastructures/anderson_darling.mojo)
uses the sample mean and sample SD with denominator n−1. Require
n ≥ 2 and a nonconstant sample, raising `constant_sample` for zero
spread. Compute the standardized values in scaled coordinates so a
mean or SD in the original units need never be reconstructed.
`anderson_darling_normal[w](data, normal)` instead uses a checked
[`NormalDistribution`](distributions.md#c33--normal-tails) and
accepts even a single value or a constant sample. Both overloads
return unadjusted A². Critical values depend on the fitting convention.

For sorted standardized observations zᵢ and the standard normal CDF
Φ, integrate the squared difference between the empirical CDF and
Φ with weight 1/(Φ(1−Φ)) against dΦ. The empirical CDF advances by
1/n per observation. Integrating between successive ranks and
collecting the endpoint logarithms gives

```text
A² = −n − Σ [(2i+1) log Φ(zᵢ) + (2n−2i−1) log (1−Φ(zᵢ))] / n.
```

Construct both weight numerators in integer arithmetic. For a run
of equal observations [i,e) their averages are i+e and 2n−i−e.
When a group is uniform, use [exponential search](../src/datastructures/bounds.mojo)
to find run boundaries and evaluate one run per SIMD lane. Scale each
contribution by its count. A partial batch sets unused counts to zero
at finite arguments. Ordinary groups use unit counts.

Evaluate the smaller normal tail q with erfc, taking log(q) directly
and log1p(−q) for the other tail. From |z| = 37.5 use the same
integration-by-parts expansion as `NormalDistribution.tails` in log
space. The omitted logarithm of the larger probability contributes
less than 10⁻²⁸⁸ in aggregate even for the longest addressable sample.
Apply the rank weight before squaring z. Report `arithmetic_overflow`
for a nonfinite sum. Round negative excursions to zero.

On sorted input, validation, fitting and the sum take O(n) time and
O(w) scratch. A run of length k costs O(1+log k) to locate and
advances k positions. Otherwise sort a private copy with stable
stdlib sort for O(n log n) worst-case work and O(n) scratch.

[Example](../examples/anderson_darling.mojo) · [Tests](../tests/test_anderson_darling.mojo)

## E068 · Power and peaks

[`oracle_snr[w, centered](signal, received)`](../src/datastructures/signal_statistics.mojo)
returns `SignalToNoise(ratio, decibels)`. Require equal nonzero lengths.
For clean signal s and received samples r set Q = Σ(sᵢ−rᵢ)².
By default P = Σsᵢ². With `centered=True` use P = Σ(sᵢ−mean(s))².
Centering leaves Q unchanged. The two results are P/Q and
10 log₁₀(P/Q).

| P | Q | Ratio | Decibels |
|---|---|---|---|
| 0 | 0 | `zero_power` error | same error |
| 0 | positive | 0 | −∞ |
| positive | 0 | +∞ | +∞ |
| positive | positive | May round to 0 or +∞ | Finite |

`crest_factor[w](signal)` gives max |sᵢ| divided by √(Σsᵢ²/n).
Require a nonempty sample with positive power. An all-zero signal
raises `zero_power`. The mathematical value lies in [1,√n] since
the peak squared is between average power and total energy.

- **Direct pass.** Sum at most 16 products per lane between compensated
  additions. For centering, subtract the first observation before
  computing Σd²−(Σd)²/n. Accept the result when it retains at least
  1/16 of Σd². Require each energy used in a ratio to lie in
  [10⁻¹³⁵,10¹³⁵]. Their ratio stays normal, and even 2⁶⁰ terms
  each below 2⁻¹⁰²² have negligible total at this scale. Nonfinite
  inputs propagate through the sum of squares and force validation.
- **Scaled pass.** Outside those conditions, validate the entire sample
  and find peak magnitudes for the signal and the residual separately.
  For centered power use the shared midrange representation. When
  subtraction overflows, halve both inputs before differencing and
  account for the factor of two in the exponent. The largest halved
  residual is then at least half the largest finite binary64 value.
  Compute the ratio with separate mantissas and exponents. If it
  overflows or falls below the normal range, add the exponent's
  contribution to the logarithm directly. For crest factor divide by
  the peak before reducing so that the peak cancels analytically.

Both operations take O(n) worst-case time and O(w) auxiliary space.

[Example](../examples/signal_statistics.mojo) · [Tests](../tests/test_signal_statistics.mojo)

## Reproduction

The pinned stdlib supplies spans, SIMD arithmetic, erfc, logarithms,
integer operations and stable sorting. Kiln supplies the statistical
operations and exceptional-case rules. Native tests compare with
stdlib sorting and direct counts, sample moments, paired normal tails
and explicit sums of squares. Run `pixi run test-linear-regression`,
`pixi run test-chatterjee`, `pixi run test-anderson-darling` and
`pixi run test-signal-statistics`. The [Boost panels](references.md#model-check-panels)
and [wave review](e-series/review-wave17.md) record the matching
domains and checks.
