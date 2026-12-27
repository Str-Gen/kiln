# Noncentral distributions

Use the [continuous distribution API](positive-distributions.md) for
density, both tails and inverses. All arguments and results are
binary64. Each value owns its parameters and any cached coefficients.
Zero noncentrality selects the corresponding central law, including
its support limits and validation. These are probability queries.
For a random sample, use a generator.

| ID and example | Constructor | Meaning |
|---|---|---|
| [E125](../examples/noncentral_beta_distribution.mojo) | `NoncentralBetaDistribution(alpha, beta, noncentrality=0)` | A fraction with a shifted numerator |
| [E126](../examples/noncentral_chi_squared_distribution.mojo) | `NoncentralChiSquaredDistribution(df, noncentrality=0)` | A squared Gaussian length |
| [E127](../examples/noncentral_f_distribution.mojo) | `NoncentralFDistribution(df1, df2, noncentrality=0)` | A ratio of scaled chi-squares |
| [E128](../examples/noncentral_t_distribution.mojo) | `NoncentralTDistribution(df, noncentrality=0)` | A shifted normal divided by an independent sample scale |

Validate positive finite shapes or degrees in argument order.
Degrees must have a positive representable half. Then check
noncentrality. It is finite and nonnegative for the first three laws
and a finite signed shift for t. Errors use `DistributionError` with
`invalid_shape`, `invalid_degrees` or `invalid_noncentrality`. A
numerical limit can raise `convergence_failure` during construction
or a query.

Call `pdf(x)` or `tails(x)` with finite observations. `cdf(x)`
selects the lower probability and `survival(x)` the upper.
`quantile(p)` and `inverse_survival(q)` take finite probabilities
in [0,1] and return the support limits at the endpoints. Overflow
of an unbounded quantile can produce a signed infinity. Use
`pdf_many[w]`, `tails_many[w]` and `quantile_many[w, upper]`
for borrowed spans. Widths 1, 2, 4 and 8 are supported. Defaults
are one lane and the lower inverse. Return an independent owned list
in input order, empty for an empty batch. Invalid inputs and
oversized pairs follow the [shared checks](../src/datastructures/continuous_distribution.mojo).

## Positive mixtures

Let K be Poisson with mean μ equal to half the noncentrality.
Conditioning on K gives the following central laws.

* Beta has parameters a+K and b on [0,1]. At zero, density is
  infinite for a < 1, b exp(−μ) for a = 1 and zero above one.
  At one use the same three cases for b, with density a+μ at b = 1.
* Chi-squared has gamma shape a+K for a = df/2 and scale two.
  At zero the three limits by a are infinity, exp(−μ)/2 and zero.
* For F use the beta mixture with a = df1/2, b = df2/2 and
  odds df1 x / df2. The density at zero is infinite, exp(−μ)
  or zero according as a is below, equal to or above one.

Chi-squared and F have nonnegative support. Outside support all
three have zero density. The returned tails take their limiting
values there.

For a component j write its lower and upper probabilities as Pⱼ
and Qⱼ. Then Dⱼ = Pⱼ − Pⱼ₊₁ = Qⱼ₊₁ − Qⱼ is nonnegative. It is
the component density in log odds or log gamma argument divided
by a+j. The incomplete beta and gamma recurrences give

* Dⱼ₊₁ / Dⱼ = x (a+b+j)/(a+j+1) for the beta coordinate x,
* Dⱼ₊₁ / Dⱼ = z/(a+j+1) for gamma argument z.

With left table index L, begin the upper sum at Q_L and add
Dⱼ Pr(K>j). For the lower side begin with P_R and add
Dⱼ Pr(K≤j) for L ≤ j < R. These follow by telescoping the
component probabilities and interchanging finite sums. Compute the
slope as the sum of (a+j) Dⱼ Pr(K=j). Report the smaller directly
and recover the large side by subtraction. This arrangement avoids
subtracting nearly equal probabilities for a small tail.

The owned table grows out from the Poisson mode until both ends
are below 1e−322 relative weight or reach the lower support. Its
16,384-entry budget is checked before growth. Build both cumulative
directions with compensated sums. R is the first tabulated index
with upper weight below 2e−18. Replacing the higher Pⱼ by P_R
there affects the lower sum by at most that fraction of P_R in
exact arithmetic. For later upper and slope terms the implementation
checks a decreasing ratio and relative term size before an early
exit. Tiny initial differences use logarithmic recovery. Long
recurrences retain a common scale until the final rounding.

## Signed t

For independent standard normal Z and chi-square V of ν degrees,
T = (Z+δ)/√(V/ν). The whole real line is supported. Reflect
negative x and δ together. Write r = |x|/hypot(x,√ν) and
c = √ν/hypot(x,√ν). Changing the chi radius to c times a new
radius U of the same law gives the positive-side upper tail

`c^ν E[exp((rU)²/2) Φ(δ−rU)]`.

The derivative of the CDF in the coordinate asinh(x/√ν) is

`c^ν E[U exp(δ rU − δ²/2)] / √(2π)`.

The cached quadrature uses positive Gauss–Legendre weights,
a power substitution at zero for small ν and additional panels
for larger shifts. The Mills ratio stabilizes the product of a
large exponential and a small Gaussian probability. When the
lower tail is very small, integrate its conditional probability
directly. A steep transition can require conditioning on Z instead,
using the gamma upper tail for V. For ν ≥ 10¹⁸ and |δ| ≤ 128,
use the limiting unit normal with location δ. This is an
approximation, as are the finite quadrature and the Poisson cutoffs.

## Work and numerical limits

If a table has K entries, construction, copies and storage cost
O(K+1). A mixture density scans at most K terms. Paired tails add
two bounded incomplete function evaluations. The radial grid uses
24- or 32-point panels in a window around √ν of half-width
11+|δ| clipped at zero. A window longer than 512, inadequate
resolution or a failed normalization check raises
`convergence_failure`. A steep lower tail may add up to 28 panels
of 24 incomplete gamma evaluations per affected lane.

Each inverse uses up to 128 bracketed Newton steps on the smaller
probability in a log, log-odds or hyperbolic coordinate. Invalid
steps fall back to bisection. The [central laws](inference-distributions.md)
retain their own limits. Queries use O(w) scratch beyond the cached
law and output. A batch adds O(n+1) work and output storage plus
at most ceil(n/w) groups of queries. Accuracy deteriorates when
adjacent representable quantiles span the requested tail, or when
very large parameters obscure a small displacement. The checks
below are sampled accuracy results.

Run `pixi run --locked test-noncentral-t-distribution` or substitute
`beta`, `chi-squared` or `f` for `t`. The [review](e-series/review-wave32.md)
records the independent checks and measurements.
