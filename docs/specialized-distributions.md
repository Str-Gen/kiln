# Reciprocal, passage, mixture and circular laws

These four types implement [ContinuousDistribution](positive-distributions.md).
Use `pdf(x)`, `tails(x)`, `cdf(x)`, `survival(x)`, `quantile(p)`
and `inverse_survival(q)`. The batch variants `pdf_many[w]`,
`tails_many[w]` and `quantile_many[w, upper]` take borrowed
`Float64` spans and return new lists in input order. Use widths
1, 2, 4 or 8 with `--fp-mode contract=off`. Width defaults to
one. The upper flag defaults to false. Empty batches return empty
lists. Queries retain no borrows and never change the distribution.

| Task | Example | Focused test |
|---|---|---|
| E129 | [Inverse gamma](../examples/inverse_gamma_distribution.mojo) | `pixi run --locked test-inverse-gamma-distribution` |
| E130 | [Inverse Gaussian](../examples/inverse_gaussian_distribution.mojo) | `pixi run --locked test-inverse-gaussian-distribution` |
| E131 | [Hyperexponential](../examples/hyperexponential_distribution.mojo) | `pixi run --locked test-hyperexponential-distribution` |
| E132 | [Von Mises](../examples/von_mises_distribution.mojo) | `pixi run --locked test-von-mises-distribution` |

## Inputs, endpoints and errors

All parameters and observations must be finite. The first three
laws have positive support. They give zero density below zero,
zero CDF at and below zero and inverse limits zero and positive
infinity. Only the mixture has positive density at zero. The
circular law uses the interval below. Probabilities include both
endpoints, with limits reversed for the inverse survivor.

Errors are cases of `DistributionError`. The shared checks use
`nonfinite_argument`, `invalid_probability` and `result_too_large`.
A failed bounded iteration gives `convergence_failure`. A batch
fails as a whole. A result outside the representable range can
round to zero, a subnormal or infinity. Very narrow laws can have
many distinct quantiles round to the same point. A small probability
need not survive an inverse followed by a forward evaluation.

## E129 · Inverse gamma

`InverseGammaDistribution(shape, scale=1)` checks positive shape
a then positive scale b. Failure gives `invalid_shape` or
`invalid_scale`. With G a unit-scale gamma variable of shape a,
the result is b/G. The [inverse chi-squared law](inference-distributions.md)
now shares these kernels and preserves its degrees and scale API.

For x positive put z = b/x. The CDF is Q(a,z) and the upper tail
is P(a,z). Invert the opposite gamma tail and divide b by the
result, retaining log coordinates in the lower gamma tail when the
quotient would underflow. The log density is
a log z − z − log Γ(a) − log x. Center the exponent at z = a for
large shape. Compute the displacement from b − ax using a fused
operation close to the transition.

`log_pdf`, `log_cdf` and `log_survival` keep the logarithmic value
through evaluation. They can return finite values after ordinary
densities or probabilities round to zero. At x ≤ 0 the first two
give negative infinity and the last gives zero. `mean()` is b/(a−1)
above shape one, and `variance()` is the squared mean divided by
a−2 above shape two. The respective divergent moments return
positive infinity.

## E130 · Inverse Gaussian

`InverseGaussianDistribution(mean=1, scale=1)` checks positive μ
and λ, with errors `invalid_location` and `invalid_scale`.
`mean()` returns μ. `variance()` gives μ³/λ.

For x positive put a = |x−μ| √(λ/x) / μ, b = (x+μ) √(λ/x) / μ.
Write φ for the standard normal density and M(z) for the ratio
of its survival function to its density. The passage density is
φ(a) √(λ/x) / x. At x ≤ μ the CDF is φ(a)(M(a)+M(b)). Above
the mean the upper probability is φ(a)(M(a)−M(b)). Below the
mean the latter expression plus erf(a/√2) gives the upper tail
when it is the smaller probability.

This form avoids exponentiating 2λ/μ. Keep b−a separately when
the two ratios almost coincide. Use divided differences of the
continued fraction for large a and a moment expansion for smaller
a. These formulas also handle a much smaller λ than μ.

## E131 · Hyperexponential mixture

`HyperexponentialDistribution(weights, rates)` borrows two equal,
nonempty spans. Require nonnegative weights with at least one
positive value and strictly positive rates, including at zero
weight. The errors are `invalid_weights` and `invalid_rate`.
Scale by the largest weight before summation. Own a list of the k
positive-weight phases in input order. Copies own independent lists.

For normalized weights pᵢ and rates rᵢ, sum the exponential
densities pᵢ rᵢ exp(−rᵢ x) and the lower and upper probabilities of
each phase. Use compensated sums. Compute `mean()` as the weighted
mean of 1/rᵢ. `variance()` adds the weighted mean of 1/rᵢ² to the
variance of the phase means. A limiting infinite value is possible
when rates are very small.

The inverse Gaussian and mixture share a bracketed solver. Try
twelve safeguarded Newton steps, then bisect by the ordered bit
patterns of positive floating-point values. Each binary step at
least halves the number of possibilities up to rounding. At most
63 steps isolate adjacent values. For a mixture, keep constant terms
separate from the small probabilities when computing the equation
residual. This resolves some quantiles even when the ordinary CDF
rounds to the target over a long interval.

## E132 · Von Mises

`VonMisesDistribution(mean=0, concentration=1)` uses radians on
[μ−π, μ+π]. Reject a nonfinite center or collapsed endpoints as
`invalid_location` and a negative or nonfinite concentration κ as
`invalid_concentration`. Outside this interval the density is zero.
Inputs do not wrap. At κ = 0 the law is uniform. `mean()` returns
the chosen center. `variance()` is the circular quantity
E[1−cos(X−μ)], between zero and one.

Normalize exp(−2κ sin²((x−μ)/2)) by positive Gauss integrals.
Set u = max(1,√κ) |x−μ|. Store right-tail integrals every two
scaled units and finish a query with one partial panel. Beyond
u = 64 the bound exp(−2u²/π²) makes the omitted probability
smaller than a minimum subnormal. Densities use the original
angle. For inversion bracket the answer with the stored tails.
Near the median invert the integral from the center to the query.
Further out use a logarithmic step on the smaller tail. Limit the
safeguarded solve to 72 iterations.

## Work and accuracy

All scalar queries use constant scratch at fixed precision.
Mixture construction takes O(n) work and O(k) owned space for n
inputs. Its queries and copies take O(k) work. Other constructors,
queries and copies have fixed bounds, including the circular table
of at most 33 boundaries. For n observations add O(n) output and
sum the query costs. Vectorization operates on independent
coordinates or quadrature nodes. See [Wave 33](e-series/review-wave33.md)
for reference error budgets, conditioning and measured times.
