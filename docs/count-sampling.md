# Sampling count distributions

A sampler is an immutable distribution with an explicit random word
source. Seed a [local engine](../src/datastructures/random_engines.mojo)
once, then call `sample(engine)` or `sample_into(engine, Span(buffer))`.
The batch form fills the supplied span in order. It consumes exactly
the words that individual calls would consume.

| Constructor | Count | Parameter range |
|---|---|---|
| [`BinomialSampler(n,p)`](../examples/binomial_sampler.mojo) | Successes in n independent trials | 0 ≤ n ≤ 2³¹−1, 0 ≤ p ≤ 1 |
| [`NegativeBinomialSampler(r,p)`](../examples/negative_binomial_sampler.mojo) | Failures before r successes | Integer 1 ≤ r ≤ 1,000,000, 0 < p ≤ 1 |
| [`GeometricSampler(p)`](../examples/geometric_sampler.mojo) | Failures before the first success | 0 < p ≤ 1 |
| [`PoissonSampler(rate)`](../examples/poisson_sampler.mojo) | Events in one interval | 0 ≤ rate ≤ 2⁴⁰ |

All probabilities and rates must be finite. For example, to model
the number of attempts through the first success, add one to the
geometric result with an overflow check. For probability queries
see [count laws](count-distributions.md) and [binomial and
Poisson probabilities](distributions.md). Their parameter limits
differ. The negative binomial sampler uses integer success counts.

## Streams and failure

All four samplers own their parameters. Construction, copying and
storage are O(1). A draw returns an `Int`. The engine is borrowed
mutably and holds all changing state. An empty span and point masses
consume no words. A failed draw can still advance the stream.
Earlier results remain in the output span and the failing element
and later elements are unchanged. No references survive the call.

`DistributionError.invalid_trials` precedes `invalid_probability`
when both arguments are bad. Poisson uses `invalid_rate`. Very long
waits can exceed `Int.max` and raise `result_too_large`. A rejection
stage raises `convergence_failure` after 256 unsuccessful proposals.
The lower-level `random_bits` routine assumes an independent
uniform source within the advertised bounds. There is no finite
draw bound for a broken source that never supplies an acceptable
word. No engine here is intended for cryptographic use.

`GeometricSampler.from_unit(u)` accepts 0 ≤ u < 1 and maps the
uniform grid by rounding log(1−u)/log(1−p) down. A jump belongs
to the cell on its right. At p = 1/2 this also works exactly
immediately below each jump. For other probabilities, values near
a boundary can differ by one through floating-point rounding.
The continuous model extends beyond the largest supplied uniform
value. The stream uses a finite 53-bit grid.

## Cost and reproducibility

Binomial and Poisson use a short recurrence at small means and
transformed rejection elsewhere. Expected work per draw is O(1)
with independent uniform words. The geometric transform takes one
53-bit unit unless success is certain. Negative binomial sums r
waits when r ≤ 8 or the mean exceeds 2³⁶, taking O(r) expected
work. Otherwise it mixes gamma and Poisson draws in expected O(1)
work. Storage is constant in all cases.

Replaying a seed requires the same source, sampler, build and
sequence of calls. Changing floating-point contraction, elementary
functions or rejection rules can alter later draws. The [comparison
report](e-series/review-wave34.md) identifies which streams matched
Boost draw for draw. For a custom result type implement
[`RandomSampler`](../src/datastructures/random_sampler.mojo) with
`Output` and `sample`. The [eight-sided die](../tests/test_poisson_sampler.mojo)
uses the default batch method with a power-of-two word source.
