# Gamma draws, proportions and variance ratios

Use a [local engine and a sampler](count-sampling.md#streams-and-failure)
to produce a sequence of `Float64` values. Supply a mutable
`RandomWordEngine` to `sample` for one draw, or to `sample_into`
with a writable span for several. The span may be empty. See
the linked examples for seeding and repeatable draws.

| Sampler | Interpretation | Additional output |
|---|---|---|
| [`GammaSampler(shape, scale=1)`](../examples/gamma_sampler.mojo) | Mean = shape × scale | `sample_log` |
| [`BetaSampler(alpha=1, beta=1)`](../examples/beta_sampler.mojo) | Split a unit amount into two shares | `sample_pair` |
| [`ChiSquaredSampler(df)`](../examples/chi_squared_sampler.mojo) | Sum of df squared standard normals, extended to real df | `sample_log` |
| [`FisherFSampler(df1, df2)`](../examples/fisher_f_sampler.mojo) | Ratio of independent chi-squared values divided by their respective degrees | `sample_log` |

All parameters are positive and finite. For degrees of freedom
the half must also be representable and positive. The gamma scale
is in the same units as the result. To use a rate, take its
reciprocal as the scale. Constructors validate in argument order,
own their inputs and take constant time and storage.

## Small results and large ratios

`sample_log` draws on the natural logarithmic scale. A draw so small
it would round to zero can have a finite log value. The logarithm
itself may overflow for extremely small shapes. `sample_pair` draws
one beta split, evaluating the smaller share directly. For example,
when the first result rounds to one, the second result can still
be positive. These methods each advance the stream once through
the same generation procedure as `sample`. To compare the outputs,
use two copies of the original stream.

All four samplers use constant scratch space and expected constant
work per value under independent uniform input words. An ordinary
draw may round to zero. Overflow raises `result_too_large`.
A rejection stage can raise `convergence_failure` after 256
unsuccessful proposals. Only the engine and completed span prefix
may change on failure. There are no cached normals, global random
state or retained borrows. Reproducibility requires the same build,
parameters, seed and calls. See [Wave 35](e-series/review-wave35.md)
for finite-grid effects, timing and comparison limits.
