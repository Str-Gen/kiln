# Streaming statistics

`RunningStats()` starts empty. Feed it finite Float64 observations with
`update(x)` or `update_all(Span(samples))`. The latter borrows the span
only for the call. Merge another summary with `stats.merge(part)`, leaving
`part` untouched. Empty batches and empty right partitions do nothing.
An empty left partition adopts the right one. Use `reset()` to start over.
Copies are independent. There are no escaping references.

`count()` always returns an exact Int. `mean()` and `population_variance()`
raise on empty input. A singleton has its own mean and zero population
variance. `sample_variance()` requires at least two observations.
Population and sample denominators are n and n−1, respectively.

For two columns, nonnegative weights, explicit window expiry or an
approximate percentile, use the [other streaming summaries](streaming-summaries.md).
They share this error type. Paired and rolling updates reuse the same
centered recurrence, and bulk paired and weighted updates share the
balanced lane reduction.

## Centered moments

Maintain n, a reference value a, the mean offset u and the sum M of squared
deviations from the mean. The mathematical mean is a+u. Centering first at
the initial sample retains small variations around a large common offset.
For a new value x set d = (x−a)−u, then u' = u+d/(n+1). The old centered
deviations sum to zero. Shifting their center adds n(d/(n+1))², and the new
point adds (dn/(n+1))². Thus M' = M + d·(d·(n/(n+1))). This is the online
centered-moment recurrence with a nonnegative correction.

To combine partitions of sizes n and m let d be the second mean minus the
first, computed from the differences of reference values and offsets. The
new mean shifts by d·m/(n+m). The first partition contributes its M plus
n(d·m/(n+m))². The other contributes its M plus m(d·n/(n+m))². The two
corrections sum to d²·nm/(n+m). This also explains the empty identity.
Use CLRS, *Introduction to Algorithms*, fourth edition §§2.1 and 3.1 for
the loop invariant and accounting. The formulas follow by expanding the
squared deviations above.

State, copies, single updates, merges, resets and queries cost O(1). Bulk
ingestion costs Θ(n+1) worst case and no per-sample allocations. Floating
operations round. Different merge orders can produce different answers.

## Failure and rounding policy

All ingestions are transactional. Check states before use, check count
capacity before reading a batch, and commit only finite results. A failed
call leaves the receiver unchanged. Errors are typed as `StatisticsError`.

* `insufficient_samples` covers the undefined queries above.
* `nonfinite_input` rejects NaN and either infinity.
* `count_overflow` rejects a combined count above 2⁵³. All allowed counts
  convert exactly to Float64 on these 64-bit targets.
* `arithmetic_overflow` rejects nonfinite intermediate moments, even if a
  rescaled result might be representable.
* `invalid_state` rejects inconsistent counts, nonfinite fields, a
  noncanonical empty or singleton state and negative squared deviation.
  Fields prefixed with an underscore are internal. Use only constructor,
  copies and methods. Checks cannot establish the history of forged data.

No negative variance is clamped. Underflow may lose small contributions.
The offset can lose precision for data far from the initial sample.
Use finite inputs whose centered moments fit Float64. The ordered scalar
bulk default follows the same sequence of updates as individual calls.

## Bulk order and bounds

For a fixed compilation target and floating settings, use `update_all(data)`
to preserve the scalar order across batches. Each iteration absorbs one
point. The code reuses the mean shift, evaluating the moment increment
as d·(d−shift). Multiplying d by the rounded reciprocal of n+1
lets the division proceed independently of the running mean. This can
differ by a rounding step from dividing d by n+1 directly. The state
must be finite before committing the working copy.
Once the offset or sum of squares becomes nonfinite, further updates
cannot restore a finite pair.

`stats.update_all[simd_width_of[Float64]()](data)` uses the width from
`std.sys`. Any positive power of two can be specified, including one.
For width w > 1, each lane j summarizes samples j, j+w, … in the complete
vectors. Adjacent pairs merge, then groups of four, eight and so on.
Combine the result into the previous state and process the fewer than w
remaining values in order. With fewer than w values the entire batch uses
the ordered recurrence. All loads support scalar alignment. The loop
does Θ(n) lane work, followed by w−1 merges only when n ≥ w. Scratch is
O(w), constant at fixed width. No worker threads or heap buffers are
needed. Every value can affect the answer, giving an Ω(n) input bound.
The identity is exact. Floating addition and merge are not associative.

## Checks and numerical limits

Run `pixi run --locked test-statistics` and
`pixi run --locked example-statistics` with the locked compiler. Both use
`--fp-mode contract=off`. The [solver](../examples/statistics.mojo)
retains just four fields for its loss history. No accumulator trait is
needed for a single implementation.

The pinned stdlib supplies List length and SIMD reductions. The tests
compare counts directly and compute an exact symmetric integer example
using `reduce_add` for the sum and squared deviations. The general
reference is a separate two-pass Mojo List calculation. Sum x−a, divide
once, then accumulate squared deviations with compensated summation.
Keep the center in translated coordinates until the mean is reported.
This avoids introducing a second error by squaring differences from a
rounded, large absolute mean. The fixture sums in translated coordinates
are exact dyadic values within Float64 precision.

For the bounded tests put ε = 2⁻⁵², R = max |x−a|, s = 32nε, and V
equal to the reference population variance. Compare means within
2ε|mean| + sR, population variances within sV + (sR)² and sample
variances within twice that last quantity. These are test allowances,
not universal forward error bounds. The linear factor budgets a small
constant number of roundings per observation and merge when nε is small.
The first mean term permits rounding back to the original coordinates.
Near zero the spread controls the absolute tolerance. The squared term
accounts for residual center error in the second moment and n/(n−1) ≤ 2
covers the sample denominator. Constant streams require exactly zero
variance, even at large offsets. See the [accuracy trace](references.md#boostaccumulators-streaming-moments)
and [timings](algorithm-benchmarks.md#streaming-statistics).
