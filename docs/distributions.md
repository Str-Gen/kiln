# Probability distributions

Use the [native API](../src/datastructures/distributions.mojo) through
`pixi run example-distributions`. Run `pixi run test-distributions`
for the [independent checks](../tests/test_distributions.mojo).
Use Float64 with round-to-nearest-even, gradual underflow and
`--fp-mode contract=off` without reassociation. `cdf(x)` means
P(X ≤ x), `survival(x)` means P(X > x), and `tails(x)` where
provided returns both in that order. `DistributionError` reports
parameter or argument failures. Valid queries do not mutate a law
or retain references. The pinned stdlib supplies math primitives.
No corresponding distribution types were found in it.

The [driver](../benchmarks/distributions.mojo) follows the
[offline package procedure](horizon.md#verification-method).
The tables give median nanoseconds per operation (MAD) over seven
measurements after two warmup batches on CPU 3. Prepare the input
outside timing, check each result and cycle the queries. Keep each
probability y and consume round(65536y) plus an indicator for a
normal, nonzero result. Compare full precision separately using the
[probability protocol](references.md#c33--normal-tails). Observed
errors on finite grids describe those fixtures. The analytic
truncation bounds below exclude floating-point roundoff.

## C33 · Normal tails

The [continuous distribution interface](positive-distributions.md#the-shared-interface)
also provides normal density, lower and upper quantiles and batches.
The normal density at a standardized displacement z is
`exp(−z²/2 − log(scale) − log(√(2π)))`. See the [extension checks](e-series/review-wave26.md).

`NormalDistribution(mean=0, scale=1)` checks the finite mean first
and requires a positive finite standard deviation. Construction,
copies and finite-argument queries take O(1) time and storage, with
two parameters and no allocation. Divide the difference by scale.
If subtraction overflows, the operands must have opposite signs.
Dividing before subtracting then avoids intermediate overflow when
the standardized difference is representable. Any remaining overflow
saturates the tails.

By symmetry the small side at distance z from the mean in standard
deviations is Q(z) = erfc(z/√2)/2. Compute it directly and subtract
from one only for the larger side. At z=9 that side already rounds
to one, with a nonzero complement. Use the pinned scalar `std.math.erfc`
below 37.5. Above that point halving an already rounded subnormal
can lose the last bit. Repeated integration by parts gives, for
r=1/z² and standard density φ,

    Q(z) = φ(z)/z × (1 − r + 3r² − 15r³ + 105r⁴ − 945r⁵ + 10395r⁶ + R).

Each remainder is a signed integral against a positive density
times an inverse power. The next step bounds |R| by 135135r⁷,
below 1.25×10⁻¹⁷ here. Evaluate the polynomial by fused multiply-add.
Split exp(−z²/2) into two normal factors exp(−z²/4), recovering the
square residual with a fused operation and applying its first-order
exponential correction. Only the last product enters the subnormal
range. For z≥39, φ(z)/z is below half a subnormal step, so return
zero. This also avoids the pinned scalar exp cutoff on very negative
arguments. Standardization and transcendental rounding matter most
far from the mean because the logarithmic derivative grows like z.

### Independent integration

Transform t=z+u/(1+z) in the defining integral. For b=1+z, integrate
g(u)=exp(−zu/b−u²/(2b²)) on [0,40], then scale by φ(z)/b.
Convexity of the negative log bounds the omitted integral by
g(40)b/(z+40/b) ≤ 2 exp(−39.5). With v=u/b, bound |g⁽⁴⁾| by

    ((1+v)⁴ + 6(1+v)² + 3) exp(−v²/2) ≤ 50.

Indeed (1+v)⁴ ≤ 8(1+v⁴), (1+v)² ≤ 2(1+v²), and the maxima
of v² and v⁴ times the exponential are 2/e and 16/e². Thus the
composite Simpson bound before scaling is 40h⁴×50/180, with
h=40/131072. Sum with a correction term and split the final
exponential to avoid premature underflow. Check 21 distances
through 39 with a 5×10⁻¹³ relative budget plus two subnormal
steps, allowing for quadrature and arithmetic. A further 35
points in [38.460,38.494] at spacing 0.001 use 32,768 panels
and require the same last bit. That regression first exposed the
rounding problem. Check symmetry, monotonicity on a 1/64 grid,
rescaling, extremes and `std.math.erf` centrally and `erfc`
on both sides.

### Measurements

Against the widened [Boost reference](references.md#c33--normal-tails)
both CPUs gave maximum absolute error below 1.12×10⁻¹⁶ and residual
relative error below 2.57×10⁻¹³ across 145,738 outputs. All 3,499
references within 20 subnormal steps of zero matched exactly.
The table reports n=16,384. The stdlib column uses the direct formula
and therefore permits double rounding at the smallest tails.

| Host and standardized query | Checked | Direct erfc | Boost |
|---|---:|---:|---:|
| Intel CDF [−2,2) | 29.7 (0.018) | 28.6 (0.10) | 17 (0.049) |
| Intel survival [−2,2) | 30.4 (0.36) | 26.6 (0.027) | 16.3 (0.10) |
| Intel survival [5,13) | 28.9 (0.40) | 24.6 (0.0052) | 19.5 (0.087) |
| Intel survival [35,39) | 45.9 (0.28) | 53.8 (0.023) | 77.5 (0.82) |
| AMD CDF [−2,2) | 32.5 (0.084) | 28.3 (0.057) | 14.5 (0.11) |
| AMD survival [−2,2) | 32.2 (0.051) | 28.2 (0.029) | 14.2 (0.17) |
| AMD survival [5,13) | 31.9 (0.22) | 28.2 (0.067) | 22.4 (0.018) |
| AMD survival [35,39) | 35.5 (0.035) | 42.3 (0.014) | 35.5 (0.083) |

Direct erfc and Boost were faster centrally. The extreme-tail
correction addressed a correctness issue and helped the far-tail
batch compared with direct erfc on these hosts.

## C34 · Bounded binomial counts

`BinomialDistribution(trials, p)` accepts 0…1,000,000 independent
trials with common finite success probability 0≤p≤1. Validate the
count first. Store two scalars, with O(1) construction and copies.
All Int thresholds are valid. The law has support 0…n, a single
point at zero for no trials or p=0, and a single point at n for p=1.
`pmf(k)` returns P(X=k). All queries use O(1) scratch with at most
n recurrence steps. The cap bounds both work and accumulated error.

For 0<p<1 set a relative weight 2⁵¹² at m=⌊(n+1)p⌋ and walk down
and up. The identity for adjacent binomial coefficients gives

    w(j+1)/w(j) = (n−j)p / ((j+1)(1−p))
    w(j−1)/w(j) = j(1−p) / ((n−j+1)p).

These ratios decrease away from m. Rounding (n+1)p can place m
one position above the exact mode near a tie. After the first step
in either direction the remaining weights are nonincreasing even
then. The common scale cancels in normalization. Total weight
is below 2⁵³³, and the large scale keeps contributions relevant
to subnormal results representable. Store the weight at k as well
as compensated sums through k and strictly above it. Divide the
smaller sum by the total, then form its complement. Do the final
division for the mass separately. No tail is recovered by subtracting
a near-one probability.

Once the remaining terms on a side all belong to the same bucket
and the point of interest has been visited or lies on the other side,
stop when the current weight is ≤10⁻²³ of that bucket. At most
10⁶ terms remain there, giving ≤10⁻¹⁷ relative omission in exact
arithmetic. Independently a weight below 10⁻¹⁸⁵ leaves less than
10⁻³³³ of normalized mass. Results can round to zero.

### Review and checks

A first direct ratio product missed seven of 24,141 probabilities
in the AMD comparison, with a maximum relative discrepancy of
1.665×10⁻¹² after allowing two subnormal steps. The regression uses
n=10⁶, p=0.2 and k=214400. Binary64 p/(1−p) is exactly
(1+1/14411518807585587)/4. Sum the logs of the rational factors
with `log1p` and apply the constant correction once for 14,400
steps. Repeated rounding of the plain odds affected the distant mass.
For ratios ≥1/2, compute numerator minus denominator with a fused
operation, divide that difference by the denominator, then add
the proportional change to the weight with one fused rounding.
For smaller ratios, multiply before dividing to protect tiny p.

Build Pascal rows independently and check each entry against
`std.math.comb`. For n=0…20 and p=a/8, a=0…8, accumulate both
integer tails on denominator 8ⁿ≤2⁶⁰ before converting once for the
test. Check reflected distributions, total mass, monotonicity,
step sizes, zero and one trials, signed threshold extremes,
p=2⁻¹⁰⁷⁴ and a million trials. The driver also checks log masses
against `lgamma` where the result exceeds 10⁻²⁸⁰. Its 10⁻⁷ log
allowance covers cancellation between terms of size about 10⁷.
Use the tighter [probability comparison](references.md#c34--binomial-counts)
for the full accuracy check.

### Measured cost

Both hosts produced identical native results on 8,047 triples.
The maximum absolute discrepancy from Boost was below 4.45×10⁻¹⁶.
The maximum residual relative discrepancy was below 3.13×10⁻¹⁴.
The two Boost toolchains differed by one binary64 step in 16 of
24,141 values across 14 rows. Each passed the stated tolerance.

Time for both tails together in ns (MAD) follows. The upper
workload clamps overshoots at n, so at n=8 its keys all hit an
endpoint. Those timings do not characterize an interior tail.

| Host and workload | n | Native | Boost |
|---|---:|---:|---:|
| Intel central | 8 | 18.4 (0.015) | 20.5 (0.014) |
| Intel central | 2,048 | 840 (0.46) | 720 (0.55) |
| Intel central | 1,000,000 | 17,300 (19) | 2,180 (4.6) |
| Intel rare | 1,000,000 | 473 (1.7) | 493 (4) |
| Intel upper | 1,000,000 | 18,200 (17) | 294 (1.4) |
| AMD central | 8 | 21 (0.0049) | 25.7 (0.02) |
| AMD central | 2,048 | 1,040 (0.26) | 707 (0.20) |
| AMD central | 1,000,000 | 21,500 (28) | 2,120 (1.9) |
| AMD rare | 1,000,000 | 543 (0.69) | 480 (0.62) |
| AMD upper | 1,000,000 | 22,600 (26) | 306 (0.62) |

The recurrence is competitive for small counts and some narrow
laws. It costs considerably more on broad laws and distant upper
queries. Repeated queries do not cache a table.

## C35 · Poisson counts

`PoissonDistribution(rate)` accepts a finite λ≥0 and stores one
Float64. Zero gives unit mass at zero. For negative k the CDF and
`pmf(k)` are zero and survival is one. All signed Int thresholds
are accepted. Construction, copies and scratch are constant size.
No rate-dependent allocation, unbounded summation or subtraction
from a rounded near-one CDF is required. Tails and masses can
underflow independently.

### Small thresholds

For 0≤k<65,536 and λ≥131,072, the lower-tail Chernoff bound
exp(−λ/8) at half the mean is below half a subnormal step.
Otherwise start with weight 2⁵¹² at ⌊λ⌋. Adjacent masses have
upward ratio λ/(j+1) and downward ratio j/λ. Sum as in C34,
with the same early exits. The two walks together take at most
262,144 steps. Beyond the cap the upward ratio is below 1/2,
so the infinite remainder is less than the last included weight.
Even without early exit, Markov's inequality applied to 2ˣ gives
a tail bound of exp(λ−262144 log 2), far below underflow.

### Large thresholds

For k≥65,536, avoid a walk of length proportional to √k. Integrating
by parts k times identifies the CDF with the integral of
exp(−t)tᵏ/k! from λ to infinity. Its value **at** λ as a density is
the Poisson mass at k. Divide by the integral over the full positive
axis to remove the unknown normalizing constant. Use the substitution

    t = k(1+r),   u = sign(r)√(2(r−log(1+r))),   s = √k u.

The integrand relative to its mode becomes exp(−s²/2). The Jacobian
is √k F(u) with F=dr/du. Let N be the full integral of
φ(s)F(s/√k), where φ is the standard normal density. For λ≥k,
integrate from z=|s(λ)| to infinity and divide by N to get the CDF.
For λ<k, integrate the reflected side for survival. In either case
the point mass is φ(z)/(√k N).

Form λ−k before dividing. Above 2⁵³ subtract an exactly representable
multiple of 2,048 and then its low bits. This preserves differences
between adjacent counts near Int.max. Past 48√k in either direction
the transformed distance exceeds 44 by monotonicity and the bound
2(r−log(1+r))≥r²/(1+max(0,r)) at the cutoff. Inside, |r|<3/16.
Evaluate 2(r−log(1+r))/r² as the sum of 2(−r)ʲ/(j+2), j=0…25,
with remainder bounded by 2(3/16)²⁶/(28(1−3/16)) < 1.11×10⁻²⁰.
Multiply its square root by |λ−k|/√k. At z≥39 both the distant
tail and the density round to zero. Indeed F≤1+|u| and N≥1/2.
For r≥0 use r/√(1+r)≤u≤r and F=(1+r)u/r. For r=−v<0,
−v−log(1−v)≤v²/(2(1−v)) gives F≤1. These bounds reduce the
distant tail to at most 2(Q(z)+φ(z)/√k).

### Coefficients and truncation

Write r=uA(u). Implicit differentiation gives A²+uAA′=1+uA.
With a₀=1, coefficient matching yields

    aₙ = aₙ₋₁/(n+2) − (1/2) Σ aⱼ aₙ₋ⱼ     for 1 ≤ j < n,
    cₙ = (n+1)aₙ,     F(u) = Σ cₙ uⁿ.

Generate through degree 48 at compile time. To bound the omitted
coefficients replace the minus with plus and 1/(n+2) by 1/3.
The resulting nonconstant majorant B satisfies
B=w(1+B)/3+B²/2. Iterating from zero at w=1/2 is increasing
and bounded by 1/3. Consequently |aₙ|≤2ⁿ/3 for n≥1, the series
converges here and solves the implicit equation on the branch
through zero. At |s|≤48 the tail of F is bounded by the sum of
(n+1)(3/8)ⁿ/3 for n≥49, less than 3.62×10⁻²⁰. Outside this
interval the true integrand is bounded by (1+|s|/√k)φ(s).
Each polynomial term times φ decays with log slope at most −47
in |s| there. Even the combined integral beyond 48 is below 10⁻⁴⁹⁰.

Use Jⱼ=∫ from z to infinity of φ(s)(s/√k)ʲ ds. Integration by
parts gives J₀=Q(z), J₁=φ(z)/√k and

    Jⱼ = (z/√k)ʲ⁻¹ J₁ + ((j−1)/k) Jⱼ₋₂.

Flip odd signs for the reflected side. The full integral uses
only even moments, beginning with one and multiplying by
(j−1)/k at each even order. Compensate both sums. The work bound
on this branch is fixed by the two degrees, with 49 coefficients
shared read-only. Arithmetic error, particularly rounding in z
before exponentiation, dominates the analytic omissions.

### Checks and limits

Use `std.math.factorial` through 20, explicit upper sums through
512, and an independent two-sided recurrence normalized at the
requested count for offsets through four standard deviations up to
k=2³². Allow 3×10⁻¹² relative plus two subnormal steps for those
long plain sums. Test the switch at 65,536, successive CDF increments
through Int.max, the smallest rate, zero-count underflow at rates
745 and 746, and the largest finite rate. The timing preflight also
checks adjacent mass ratios and cumulative steps.

[External comparison](references.md#c35--poisson-counts) is partial.
The direct distribution exceeded its iteration budget on large
counts and disagreed with refined integration on smaller ones.
Keep the direct results for diagnosis. Use separate quadrature
for k≥10⁹ in the accuracy trace. No external implementation is
called from the package or used as a fallback.

### Measurements and comparison gaps

All 30,810 native results passed the selected comparison rule on
both hosts, with maximum absolute error below 3.47×10⁻¹⁶ and
residual relative error below 5.39×10⁻¹³. Native streams matched
bit for bit. The two reference builds differed on the survival
and mass at row 4,127, by at most 1.09×10⁻¹³ relatively. Direct
Boost results exceeded tolerance against separate integration on
910 of 2,022 values in the large-count overlap, by up to
3.74×10⁻¹⁰ relatively. Changing quadrature order and panel size
there changed each integral by at most 1.16×10⁻¹⁶ relatively.

The table reports five of 15 matched query groups. Times below
are ns (MAD), with the original unscaled moment accumulation.
The n=65,536 central group crosses the algorithm switch.

| Operation and λ | Intel native | Intel Boost | AMD native | AMD Boost |
|---|---:|---:|---:|---:|
| CDF 1 | 141 (0.15) | 36.8 (0.016) | 79.1 (0.014) | 21.2 (0.02) |
| CDF 1,024 | 4,200 (0.88) | 334 (0.95) | 2,230 (2.8) | 196 (0.07) |
| CDF 65,536 | 16,600 (12) | 1,600 (6.1) | 8,840 (3.2) | 985 (2.9) |
| CDF 1,000,000 | 398 (0.11) | 5,770 (3) | 216 (0.0088) | 3,590 (1.3) |
| Mass 1,000,000 | 397 (0.088) | 43.5 (0.047) | 220 (0.78) | 18.8 (0.02) |

The fixed-work branch helped large central CDF queries. The
recurrence was expensive at smaller counts. Individual mass queries
also pay for both tails here. Direct Boost mass evaluation won at
all matched sizes. Native timings at λ=2³² are unpaired.

### Final rounding of distant Poisson tails

A stricter check isolated one survival value at λ=191400.01008127938,
k=208448. The original implementation rounded to eight minimum
subnormal units. A separate sum from the mode and the external
distribution gave nine. The old value lay within the two-step
allowance, but rounding terms before adding the corrections lost
a representable unit. For z≥37.5 use a common factor of 2⁵¹²
for Q, the moment terms, density and final denominator. Divide once
at the end. At this input the test walks 24,000 counts below the
mode and 2,000 beyond k. The upward ratio beyond k is less than
0.92, making the uncomputed upper remainder less than 10⁻⁷⁰ of
the mass at k. The lower omission is bounded by the Poisson
lower-tail Chernoff bound exp(−24000²/(2λ)) < 10⁻⁶⁵⁰. The revised trace
requires exact matches through 20 subnormal steps.

The stricter replay passed on both hosts, including the complete
native wave after adding this regression. The earlier problems
with the direct large-count comparison remain. Repeating all 15
matched groups gave the following sample. Intel CDF and mass at
one million took longer in this run. The two runs cannot isolate
the cause of that change.

| Fixture | Intel native | Intel Boost | AMD native | AMD Boost |
|---|---:|---:|---:|---:|
| CDF 65,536 | 1.66e+04 (11) | 1.6e+03 (4.7) | 8.84e+03 (2.3) | 987 (0.23) |
| CDF 1,000,000 | 511 (0.12) | 5.78e+03 (4.9) | 215 (0.04) | 3.59e+03 (1.2) |
| Mass 1,000,000 | 511 (0.24) | 43.4 (0.19) | 214 (0.64) | 18.8 (0.011) |
| Survival 1,000,000 | 653 (0.46) | 3.74e+03 (2.4) | 271 (0.65) | 2.3e+03 (1.6) |

## C36 · Empirical CDF and inverse ranks

`EmpiricalCDF(sample)` copies a nonempty finite Float64 span,
maps either sign of zero to +0 and sorts the copy. Releasing,
editing or reallocating the original has no effect. Equal observations
remain repeated. The pinned stable sort has the
[merge bound](sample-statistics.md#c32--spearman-rank-correlation)
of O(n log(n+1)) worst-case time with O(n) scratch. The snapshot
owns n values and independent copies use O(n) time and storage.
Queries use O(1) scratch with no mutation or escaping references.

For finite x, `rank(x)` is the [upper bound](bounds.md), hence the
number r of observations ≤x. `cdf(x)` returns r/n and `survival(x)`
returns (n−r)/n, each computed as a quotient of Float64 conversions.
All three take O(log(n+1)). `len` is constant time. `at_rank(k)`
takes a checked one-based ordinal in 1…n in O(1) time.

`quantile(p)` returns the least sample value whose **reported**
CDF is at least p, including the minimum at zero. Require a finite
p in [0,1]. This definition gives step round trips when multiplying
p by n would cross a rank boundary. For example, 0.07×100 rounds
above seven. A naive ceiling would return rank eight. In a block of
equal values the actual step occurs at the last rank. Finding the
first qualifying quotient and returning its sample value therefore
works with arbitrary multiplicities.

For n≤2⁵², let r be the integer part of the rounded product pn.
The desired zero-based index is r−1 or r, with the appropriate
endpoint checks. Indeed pn≥r−1/4 by the maximum product rounding
error, and rounding (r−1)/n adds at most 1/4 in rank units. So
rank r−1 cannot qualify. If r<n, exact pn is below r+1 since that
integer is exactly representable. Rounding (r+1)/n cannot bring
it below the representable p. Compare the rounded r/n once to
decide. For larger n use the original O(log n) binary search
over the monotone quotients, including plateaus caused by rounding
large integer conversions. This deliberately picks the first
reported one even if the last few distinct ranks round to one.

The suite compares with a pinned sorted copy, independent counts
and scans for all 9,840 ternary samples of lengths 1…8 and five
longer descending sequences. Test the next lower and higher
representable probability on each step. Test index arithmetic
alone with sizes around 2⁵², 2⁵³ and Int.max without allocating
such arrays. Check source release, subspan guards, nonfinite
values and invalid ranks.

The [comparison](references.md#c36--empirical-distribution)
covered 707,784 bitwise matches per host, including an inverse
implemented with Boost.Range. Construction includes copying and
sorting, queries use an existing snapshot. Test 45 matched groups
and another 15 using the original native inverse search.

| Fixture | Intel native | Intel Boost | AMD native | AMD Boost |
|---|---:|---:|---:|---:|
| Sort uniform, 65,536 | 5.67e+06 (2.2e+04) | 6.55e+06 (2.3e+04) | 2.48e+06 (6e+02) | 2.98e+06 (3.1e+03) |
| Sort ties, 65,536 | 5.34e+06 (5.5e+03) | 1.93e+06 (2.2e+03) | 2.36e+06 (1e+03) | 8.75e+05 (2.5e+03) |
| CDF uniform, 8 | 3.68 (0.032) | 5.96 (0.0068) | 2.81 (0.0018) | 2.32 (0.00061) |
| CDF constant, 65,536 | 42.5 (0.027) | 4.29 (0.0022) | 17.6 (0.0067) | 1.52 (0.00055) |
| Inverse uniform, 8 | 3.68 (0.003) | 8.42 (0.015) | 3.51 (0.0067) | 2.85 (0.0024) |
| Inverse ties, 65,536 | 8.52 (0.016) | 25.3 (0.036) | 3.51 (0.0085) | 11.8 (0.00067) |

For uniform n=65,536 the native inverse improved from 50.5 (0.099)
to 8.55 (0.019) ns on Intel and 18.4 (0.023) to 3.51 (0.011) on AMD.
It beat the native search for every tested group. The Range adapter
was faster on AMD at n=8. Sorting long uniform arrays favored the
native snapshot, while heavy ties and constant CDF queries strongly
favored Boost at that size.
