# Heavy tails, radii and maxima

The four laws use binary64. Each owns its parameters and can be copied
in constant time. Use `pdf(x)`, `tails(x)`, `cdf(x)` and `survival(x)`
at finite observations. A pair contains the lower and upper probabilities
in that order. Use `quantile(p)` for a lower probability and
`inverse_survival(q)` for an upper probability. Each input must be
finite and in [0,1]. Quantiles at 0 and 1 return the support limits,
reversed for upper probabilities.

The [continuous interface](positive-distributions.md) also provides
`pdf_many[w]`, `tails_many[w]` and `quantile_many[w, upper]`.
Choose 1, 2, 4 or 8 lanes, default 1. The default inverse is lower.
Each call borrows a span, accepts empty input and owns its output in
input order. Scalar queries take O(1) time and space. A batch of n
uses O(n+1) time and result storage with O(w) scratch. No partial
list escapes on failure.

Constructors validate in argument order. Locations and signed shapes
must be finite. Scales and Pareto shapes must be positive and finite.
The corresponding `DistributionError` cases are `invalid_location`,
`invalid_scale` and `invalid_shape`. Nonfinite observations,
invalid probabilities and oversized paired results use the shared
[validation rules](../src/datastructures/continuous_distribution.mojo).

| Constructor with defaults | Support | Focused example |
|---|---|---|
| `ParetoDistribution(1, 1)` | x ≥ scale | [Minimum and shape](../examples/pareto_distribution.mojo) |
| `RayleighDistribution(1)` | x ≥ 0 | [Common Gaussian scale](../examples/rayleigh_distribution.mojo) |
| `ExtremeValueDistribution(0, 1)` | Real line | [Gumbel maximum](../examples/extreme_value_distribution.mojo) |
| `GeneralizedExtremeValueDistribution(0, 1, 0)` | Depends on signed shape | [Finite support limit](../examples/generalized_extreme_value_distribution.mojo) |

## E121 · Pareto

With minimum s and power a, set h = a log(x/s) on the support.
Survival is exp(−h) and density is a exp(−h)/x. The density at
the minimum is a/s. Near s, compute log1p((x−s)/s). When the
ratio overflows, subtract logarithms. A query below s has zero
density and CDF. Invert with s exp(h/a) using h = −log1p(−p)
or −log(q), folding s into the logarithm when needed.

## E122 · Rayleigh

With scale s, the radius of two independent centered normal
coordinates of standard deviation s has h = (x/s)²/2. Survival
is exp(−h) for x ≥ 0. Density is x exp(−h)/s² for x > 0 and
zero elsewhere. The quantile is s √(2h) with h as above. The
complementary probability uses `expm1` near zero in both laws.

## E123 and E124 · Maximum laws

Let z = (x−μ)/s for location μ and scale s. Gumbel uses u = z.
For shape ξ ≠ 0, the generalized law uses u = log1p(ξz)/ξ inside
the support. Set t = exp(−u). Then CDF = exp(−t), survival =
−expm1(−t) and density = exp(−(1+ξ)u−t−log s). Invert by taking
u = −log(−log p) or −log(−log1p(−q)), then z = expm1(ξu)/ξ.
Use the Gumbel limits for tiny products. An extreme standardized
value may overflow before scaling. Logarithmic evaluation can
still recover a finite quantile or a representable density.

The reported limit μ−s/ξ is a lower bound for positive ξ and
an upper bound for negative ξ. Compare against it before using the
transformation. Outside support, return zero density and the
appropriate constant tails. At that bound the density is infinite
for ξ < −1, 1/s for ξ = −1 and zero otherwise. The other end
is unbounded. The bound is rounded in binary64. A quantile may
round to that bound even at an interior probability. Near the bound
one representable step in x can cover many probability steps.
Use neighboring values to check an inverse in this regime.

Run `pixi run --locked test-generalized-extreme-value-distribution`
for the endpoint checks. See [Wave 31](e-series/review-wave31.md)
for reference methods, measurements and numerical limits.
