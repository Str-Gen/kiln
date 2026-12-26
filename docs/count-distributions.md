# Probability laws for counts

Use `pmf(k)` for P(X = k), `cdf(k)` for P(X ≤ k) and
`survival(k)` for P(X > k). For instance, the probability of at
least five successes is `survival(4)`. Every `Int` threshold is
valid. `tails(k)` returns the lower and upper probabilities in that
order. Use the small tail directly, even when the other rounds to one.

| Constructor | What it counts | Inputs |
|---|---|---|
| [`BernoulliDistribution(p)`](../examples/bernoulli_distribution.mojo) | Success in a single trial, zero or one | 0 ≤ p ≤ 1 |
| [`GeometricDistribution(p)`](../examples/geometric_distribution.mojo) | Failures before the first success | 0 < p ≤ 1 |
| [`NegativeBinomialDistribution(r,p)`](../examples/negative_binomial_distribution.mojo) | Failures before r successes, extended to real r | r > 0, 0 < p ≤ 1 |
| [`HypergeometricDistribution(marked,draws,population)`](../examples/hypergeometric_distribution.mojo) | Marked objects among draws without replacement | Integer counts from zero through population, at most 1,000,000 |

All parameters are owned. Probabilities and r must be finite.
Construction checks `invalid_shape` before `invalid_probability`
for the negative binomial. Impossible urn sizes or counts report
`invalid_trials`. A zero probability of ever succeeding cannot
define a finite waiting count. When success is certain both
waiting counts are zero.

## Integer inverses

`support()` returns the minimum and an optional maximum. It uses
the actual point for deterministic outcomes. For 0 < u < 1 the
lower inverse `quantile(u)` is the first supported integer k with
`cdf(k) >= u`. The upper inverse `inverse_survival(u)` is the first
with `survival(k) <= u`. These inequalities use the computed tails.
Rounding can flatten several consecutive steps. To query a very small
upper probability, use the upper inverse directly.

The lower inverse returns the support minimum at zero and the maximum
at one. The upper inverse reverses the endpoints. An infinite endpoint
or a finite answer beyond `Int.max` raises `result_too_large`.
Invalid probabilities raise `invalid_probability`. For example, at
p = 1/2, the geometric lower inverse at 3/4 and the upper inverse at
1/4 both give one. This convention corresponds to upward integer
rounding in the Boost comparison.

## Batches and extension

For `CountDistribution` choose `pmf_many[w]`, `tails_many[w]`,
`quantile_many[w]` or `quantile_many[w, True]`. Supported widths
are 1, 2, 4 and 8. The default is scalar. Batches borrow their
inputs, validate probabilities per group, repeat a live argument
for inactive lanes and return an independent list in input order.
The pair output also checks its byte size. Failure returns no prefix.

A custom conformer implements `support` plus `mass_lanes` and
`tail_lanes`, each operating on independent signed 64-bit counts.
Respect the support and monotone tails on both sides of each jump.
See the [uniform four-point example](../tests/test_bernoulli_distribution.mojo).
The existing [binomial and Poisson](distributions.md) APIs have
their own scalar implementations.

## Algorithms and cost

Construction and copies take O(1) time and space. Bernoulli is a
two-entry table. Geometric survival at k ≥ 0 is (1−p)^(k+1).
Use `log1p` and `expm1` near a rare success. Wider groups can try a
logarithmic inverse and check both neighboring inequalities before
accepting the answer. These mass and tail queries take O(1) time.

The negative binomial lower probability is the regularized beta
Iₚ(r,k+1). For k > 0 its mass is pʳ(1−p)ᵏ/(k B(r,k)), with pʳ at
zero. At r = 1 use the geometric law. For large integer k preserve
the difference lost when converting the second shape to binary64.
The beta iteration has a fixed cap and reports `convergence_failure`
on exhaustion. See [the numerical checks](e-series/review-wave30.md).

For an urn with M marked, D draws and N objects, the support runs
from max(0,M+D−N) through min(M,D). The mass at k is proportional
to C(M,k) C(N−M,D−k). Start at floor((M+1)(D+1)/(N+2)), a mode,
and walk both ways using ratios of adjacent weights. Use a common
scale of 10¹⁵⁰ with separate compensated sums for each side of
every threshold. Stop a direction below 10⁻¹⁸⁵. At most a million
no-larger omitted weights remain, below 10⁻³²⁹ after normalization.
One mass or tail group takes O(S) time at fixed width for S support
points.

The general inverse brackets by doubling on unbounded support and
bisects the integer bracket. It uses O(log(2+answer)) tail groups,
or O(log(2+maximum)) for bounded support. Each group uses O(w)
space. A batch adds O(n+1) grouping work and result space for n
inputs. Its cost per group depends on the longest active search.
