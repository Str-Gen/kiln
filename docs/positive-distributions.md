# Positive continuous distributions

Choose the parameterization first. Each constructor checks its
parameters once and owns them. Every parameter must be finite.
Each rate, scale and shape must also be strictly positive.

| Law | Meaning | At zero | Example |
|---|---|---|---|
| `ExponentialDistribution(rate=1)` | Mean 1/rate | Density rate | [Waiting time](../examples/exponential_distribution.mojo) |
| `GammaDistribution(shape, scale=1)` | Mean shape × scale | See shape rule below | [Gamma tails](../examples/gamma_distribution.mojo) |
| `WeibullDistribution(shape, scale=1)` | Cumulative hazard (x/scale)^shape | Same shape rule | [Weibull lifetime](../examples/weibull_distribution.mojo) |
| `LognormalDistribution(location=0, scale=1)` | The mean and standard deviation of **log X** | Density zero | [Exponentiated normal](../examples/lognormal_distribution.mojo) |

For gamma and Weibull use the density limit from the right at zero.
It is positive infinity below shape one, 1/scale at one and zero
above one. Below zero all four densities and CDFs vanish and survival
equals one. All four have quantile limits zero and positive infinity.

## The shared interface

A `ContinuousDistribution` takes finite `Float64` observations and
probabilities. It exposes these operations on checked laws, including
the existing [normal distribution](distributions.md#c33--normal-tails).

| Query | Result |
|---|---|
| `pdf(x)` | Density, which can exceed one |
| `tails(x)` | Pair of lower and upper probabilities in that order |
| `cdf(x)`, `survival(x)` | P(X ≤ x), P(X > x) |
| `quantile(p)` | Invert the CDF for 0 ≤ p ≤ 1 |
| `inverse_survival(q)` | Invert the upper tail for 0 ≤ q ≤ 1 |
| `pdf_many[width](xs)` | List of densities |
| `tails_many[width](xs)` | List of lower and upper pairs |
| `quantile_many[width, upper](ps)` | List of quantiles, lower by default |

For a probability such as 1e−20 use `law.inverse_survival(1e-20)`.
The expression `1.0 - 1e-20` has already rounded to one in binary64.
The direct upper query retains the small argument. A lower quantile
at probability zero selects the lower endpoint, one selects the upper.
The survival inverse reverses the endpoints. Normal endpoints are
negative and positive infinity.

Inputs are read-only. Batch calls borrow spans and return new lists in
the original order, empty for an empty input. Width is 1 by default,
or 2, 4 or 8. The final group repeats its first live lane internally.
There is no padding or alignment requirement. An existing law and any
views into the original data remain valid after a call.

`DistributionError` distinguishes invalid rate, shape, location and
scale in constructor order. A nonfinite observation is a
`nonfinite_argument`. Invalid or nonfinite probabilities give
`invalid_probability`. A tail pair list too large for byte addressing
fails before the first point. If a numerical iteration cannot converge,
the whole query fails with `convergence_failure`. No partial result is
returned. Underflow may yield zero and overflow may yield infinity.

To define a new law, implement the density, paired tail and quantile
lane methods of [the trait](../src/datastructures/continuous_distribution.mojo).
Each lane must evaluate the same function in isolation. Kernels assume
validated input from the interface. [Ramp](../tests/test_exponential_distribution.mojo)
shows a density 2x on the unit interval.

## Evaluation and cost

* Exponential and Weibull use cumulative hazard H. Compute survival
  as exp(−H) and use −expm1(−H) near zero for the CDF. Invert with
  −log1p(−p) or −log(q). Weibull works with log H, recovering the
  small displacement near scale and moving very large or very small
  scale products into the exponential.
* Gamma uses [regularized gamma tails](probability-kernels.md) at
  x/scale. The log power already contains a factor x, so subtract
  log(x) to recover the log density at the original scale. For a ratio
  below 1e−300 use the leading asymptotic term
  `P(a,t) = t^a / Gamma(a+1) × (1+O(t))` when a ≤ 2. At larger
  shapes the lower probability here underflows. For an inverse in
  the same range include log(scale) before rounding the small root.
* Lognormal standardizes log x and computes a normal tail by symmetry.
  Reuse [the normal tail expansion](distributions.md#c33--normal-tails)
  for very large standardized magnitudes. Divide the normal density by
  x in log space. Both laws invert a direct probability through the
  complementary error function inverse and form the affine result
  with a fused multiply-add.

Construction, copying and scalar queries have bounded cost and storage.
The gamma tail series and fractions are capped at 4,096 terms, with at
most 512 bounded evaluations for inversion. With these caps a batch
costs O(1+n) time and O(width) working storage plus n owned outputs.
Extreme shape or scale can amplify rounding in standardized arguments.
Use `--fp-mode contract=off` for the tested behavior. See
[the checks and measurements](e-series/review-wave26.md).
