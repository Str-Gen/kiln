# Streaming histograms and exact tail statistics

Use `StreamingDensity` when the first samples should set fixed bin
boundaries. Use `TailStats` to keep exact order statistics for one
extreme of a long stream. If quantiles are needed throughout the
distribution, consider [adaptive marker estimates](quantile-markers.md).

| Question | Example | Native test |
|---|---|---|
| What fraction falls in each bin? | [Calibrate and count](../examples/density.mojo) | [Edges and replay](../tests/test_density.mojo) |
| What if samples have different weights? | [Two weighted columns](../examples/weighted_density.mojo) | [Scaling and SIMD](../tests/test_weighted_density.mojo) |
| What is the cutoff for the slowest requests? | [Upper quantile](../examples/tail_quantile.mojo) | [Sorted prefixes](../tests/test_tail_quantile.mojo) |
| What is the average beyond a cutoff? | [Two averaging rules](../examples/tail_mean.mojo) | [Fractional ranks](../tests/test_tail_mean.mojo) |

Run `pixi run example-tail-mean` or `pixi run test-density`. See the
[source](../src/datastructures/streaming_tails.mojo) and the
[Boost comparison and measurements](e-series/review-wave50.md).

## Calibrate a histogram

`StreamingDensity[width](cache_size, bins)` takes two positive sizes.
Choose 1, 2, 4 or 8 independent binary64 columns. Call `update(row)`
for unit weights or `update(row, weight)` for a shared nonnegative
weight. The first `cache_size` positive-weight rows set the grid for
each column. They contribute to bin masses exactly once. Subsequent
observations never move the edges. `ready()` indicates a complete grid.

Write a and b for the calibration minimum and maximum, B for the regular
bin count and h = (b − a) / B. There are B + 2 entries, numbered from
zero. `bin(i)` returns the label a + (i − 1)h and the weight in that bin
divided by `total_weight()`. This probability mass has no further
division by bin width.

- Index 0 holds every value below a, including those below its label.
- Regular bin i includes label i and excludes label i + 1.
- Index B + 1 holds values at or above the computed last label. Rounding
  can make that label differ from b.
- When a = b all labels coincide. Values below a go to the first bin
  and all other values go to the last.

A zero-weight row still needs finite values. An invalid final calibration
row can be replaced and retried. Calibration uses O(w(B + c)) space for
width w and cache size c. The final calibration call costs at most
O(w(B + c log(B+1))). Earlier calls append in amortized O(w) time.
Afterwards use O(wB) space and O(w) work for a verified direct lookup,
O(w log(B+1)) in the fallback. A query takes O(w).

## Retain an extreme

`TailStats(k)` keeps the smallest k finite values so far. Add
`upper=True` to keep the largest k. `update(x)` accepts one scalar.
`len(stream)` gives the number retained and `count()` gives the total n
seen. A `snapshot()` returns an independent `TailSummary`. Continuing,
copying or resetting a stream leaves existing snapshots unchanged.

For 0 < p < 1 let r be the binary64 product n p in the lower tail or
n (1 − p) in the upper tail. Start counting from the relevant extreme.
`quantile(p)` returns the observation at one-based rank j = ceil(r),
including the last retained rank. The two orientations can choose
different values at an exact integer boundary.

`mean(p)` uses the first j − 1 observations plus fraction r − (j − 1)
of observation j, divided by r. `mean(p, fractional=False)` takes the
whole first j observations and divides by j. For the six sorted values
−1, 2, 5, 7, 10, 11 at p = 0.25, the lower mass is 1.5 observations.
The fractional mean is 0 and the whole-observation mean is 0.5.

A heap uses O(k) space. A retained update takes O(log(k+1)) time and
a discarded candidate O(1). Snapshotting m stored values costs
O(m log(m+1)) time and O(m) space. Quantile queries are constant time.
Means use O(j) time, compensated sums and O(1) scratch. Extremely
different magnitudes can still lose small contributions.

## Failure and lifetime

Sizes, indices and capacity errors raise `StatisticsError.invalid_window`.
An empty tail, missing rank or incomplete calibration raises
`insufficient_samples`. Invalid p raises `invalid_probability`. Input
checks use `nonfinite_input` and `invalid_weight`. A stream stops
accepting data after 2⁵³ observations with `count_overflow`. A lost
or overflowing weight increment, nonfinite grid or grid that collapses
despite unequal extrema raises `arithmetic_overflow`. Failures leave
observable state unchanged. `reset()` reuses the configuration. Both
streams own their samples and copies have independent state.
