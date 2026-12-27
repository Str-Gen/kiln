# Weighted moments

[Derivation and validation](e-series/review-wave51.md) · [Weight conventions](../src/datastructures/weighted_stats.mojo)

All four operations use population weights. Give every row weight one
to recover the ordinary population quantities. Multiplying all weights
by a common positive constant preserves the mathematical result.
No correction for estimating population parameters from a sample is applied.

| Goal | API | Example |
|---|---|---|
| Paired observations | `WeightedPairedStats.update(x, y, weight)`, `population_covariance()`, `correlation()` | [Covariance](../examples/weighted_covariance.mojo) |
| Mean of powers | `weighted_moment[degree, width](values, weights)` | [Raw moment](../examples/weighted_moment.mojo) |
| Asymmetry | `WeightedShape.update(x, weight)`, `skewness()` | [Skewness](../examples/weighted_skewness.mojo) |
| Fourth moment and excess | `central_moment[4]()`, `excess_kurtosis()` on `WeightedShape` | [Merging halves](../examples/weighted_kurtosis.mojo) |

## Streaming and batch use

Both summaries own a constant amount of state. Each supports
`count()`, `total_weight()`, `reset()`, `merge(other)` and
`update_all[width](...)`. The batch call takes one immutable Float64
span per argument of `update` and retains no references. Width
defaults to 1 and can be 1, 2, 4 or 8. Batches cost O(n) time and
O(width) scratch. Single additions, merges and queries cost O(1).
Empty summaries act as merge identities. `x_stats()`, `y_stats()`
and `stats()` return independent copies of the corresponding
`WeightedStats`. Copies of either summary evolve independently.

For positive total weight W use the weighted average of each column.
Covariance averages the product of the centered coordinates. Correlation
divides by the product of the two population standard deviations and
requires two positive rows and variation in both columns.
`central_moment[k]()` averages the kth power of centered x for k
equal to 2, 3 or 4. With central moments m₂, m₃, m₄ the two shape
statistics are m₃/m₂^(3/2) and m₄/m₂² − 3. Both require positive m₂.
The standalone raw moment uses x directly, at static degree 0 through
32. It returns one for degree zero given positive total weight.
Its two passes cost O(n) time at fixed degree and O(width) scratch.

## Checked domain

`StatisticsError` reports unequal lengths, nonfinite observations or
weights, negative weights, insufficient observations and constant
columns. Validate zero-weight rows too, then omit them from all counts
and powers. The summaries inherit the 2⁵³ positive-row limit.
Checked update and merge failures preserve the old state.

Binary64 additions depend on row order, grouping and width. A nonfinite
intermediate power on a contributing row or an unrepresentable summary
can raise `arithmetic_overflow` even for a finite mathematical result.
The shape summary also rejects negative fourth sums and a zero fourth
sum with a positive second sum. Subnormal terms can round away.
Use centered queries directly on translated data.
