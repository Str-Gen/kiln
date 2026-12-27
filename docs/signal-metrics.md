# Signal sparsity and quality

All four operations borrow finite Float64 spans. Width defaults to 1.
Use 1, 2, 4 or 8 lanes, including on inputs shorter than one block.
Grouping can change rounding. Every result owns its values.

| Measurement | Use | Example |
|---|---|---|
| Inequality among magnitudes | `absolute_gini[width](x)` or `sample_absolute_gini[width](x)` | [One nonzero entry](../examples/absolute_gini.mojo) |
| Concentration of power | `hoyer_sparsity[width](x)` | [Signed samples](../examples/hoyer_sparsity.mojo) |
| Known reference stream | `CenteredSNR` | [Combine two streams](../examples/centered_snr.mojo) |
| Unknown reference | `m2m4_snr[width](x, signal_kurtosis, noise_kurtosis)` | [Moment estimate](../examples/m2m4_snr.mojo) |

## Sparsity

Require at least two observations. Gini divides the sum of absolute
differences of all unordered pairs of magnitudes by n times the
sum of magnitudes. The sample version replaces n with n − 1. Both
return zero on all-zero data. Sorting a copy preserves input order
and costs O(n log n) time and O(n) space.

Hoyer uses (√n − ‖x‖₁/‖x‖₂)/(√n − 1). Equal nonzero magnitudes
give zero and a single nonzero observation gives one. All-zero data
raises `StatisticsError.zero_power`. Normalizing by the peak handles
both very small and very large scales. Work is O(n) with O(width)
scratch.

## Known clean signal

Use [`oracle_snr[width, True]`](model-checks.md) on a whole batch.
For multiple blocks, `CenteredSNR` accumulates the same mathematical
quantity. Divide the sum of centered clean squares by the sum of
squared differences between clean and received values. A common
translation cancels. Adding a constant to the received signal alone
changes the measured noise.

Use `update(clean, received)` for one pair or `update_all[width]`
for equal spans. `merge(other)` joins independent streams, including
empty ones. `count()` reports the number of pairs and `reset()`
clears the summary. Queries, merges and single updates cost O(1).
A batch costs O(n) time and O(width) temporary storage. Copies
evolve independently. Rejected additions preserve the old state.

`result()` returns `SignalToNoise` with `ratio` and `decibels`.
An empty stream raises `insufficient_samples`, and two zero powers
raise `zero_power`. A single zero gives the corresponding infinite
decibel result. With positive powers the decibels can remain finite
even if the linear ratio rounds to zero or infinity. The stream
uses unscaled sums and the [RunningStats](statistics.md) count
bound. Overflow, a nonzero residual whose square vanishes, and
complete loss of clean variation raise `arithmetic_overflow`.
For more extreme powers use the scaled whole-batch API.

## Unknown clean signal

The M2M4 estimate assumes independent zero-mean components after
centering and uses population kurtoses, including the Gaussian
baseline of three. The defaults are one for the source and three
for noise. Specify finite values at least one. With at least two
observations the calculation costs O(n) time and O(width) scratch.

Constant input raises `constant_sample`. Invalid model parameters,
an indeterminate equation and the absence of a positive finite
solution raise `invalid_fit`. If two finite positive solutions
exist, select the larger signal-to-noise ratio. The model can be
ill-conditioned near repeated roots and pure components. A finite
estimate alone does not validate the assumptions.

[Derivation, comparisons and timings](e-series/review-wave52.md)
