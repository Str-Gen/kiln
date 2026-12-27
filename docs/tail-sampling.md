# Drawing lifetimes, passage times, maxima and t statistics

Each sampler owns its parameters and borrows a mutable
[`RandomWordEngine`](count-sampling.md#streams-and-failure).
`sample(engine)` returns one `Float64`. `sample_into(engine, output)`
writes a mutable span in the same order as repeated calls. Empty
spans consume no words. The transformations below also work with
independent coordinates supplied by the caller, without a stream.

| Sampler | Parameters | Transformation |
|---|---|---|
| [`StudentsTSampler(df)`](../examples/students_t_sampler.mojo) | Positive finite degrees with a positive representable half | `from_standard(z, chi_square)` takes a finite standard normal and a positive finite chi-squared draw |
| [`WeibullSampler(shape, scale=1)`](../examples/weibull_sampler.mojo) | Positive finite shape and scale | `from_unit(u)` accepts 0 ≤ u < 1 |
| [`InverseGaussianSampler(mean=1, scale=1)`](../examples/inverse_gaussian_sampler.mojo) | Positive finite mean μ and scale λ, with variance μ³/λ | `from_standard(z, u)` takes a finite standard normal and 0 ≤ u < 1 |
| [`ExtremeValueSampler(location=0, scale=1)`](../examples/extreme_value_sampler.mojo) | Finite location and positive finite scale for a Gumbel maximum | `from_unit(u)` accepts 0 < u < 1 |

A Student draw uses one normal pair, then the
[chi-squared sampler](gamma-sampling.md). At degrees below 0.25
the denominator stays in log space. An inverse Gaussian draw uses
one normal pair followed by a 53-bit unit. Equality at the root
selection threshold chooses the larger root. Weibull takes one
53-bit unit and can return zero. Gumbel takes a 52-bit midpoint
to avoid both infinite endpoints. Each normal pair uses two open
unit coordinates. Finite grids limit the simulated tails.

Initialization and transformations take constant time and space.
The samplers use constant scratch space and expected constant
work per value given independent uniform words. A result can
underflow to zero. `DistributionError` reports invalid arguments,
result overflow and failed rejection. The chi-squared denominator
allows 256 proposals per rejection stage. A failure can advance
the stream. A completed span prefix remains written while the
failing element and suffix are unchanged. Reproduce a sequence
with the same build, parameters, initial engine state and calls.

[Accuracy, stream comparisons and timings](e-series/review-wave36.md)
