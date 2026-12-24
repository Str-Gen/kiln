# Streaming covariance, weights, windows and quantiles

Use [RunningStats](statistics.md) for a single unweighted stream. These
four summaries accept Float64 observations without retaining an unbounded
history. Import them and `StatisticsError` from `datastructures`.

| Need | API | Example |
|---|---|---|
| Two readings taken together | [PairedStats](../src/datastructures/paired_stats.mojo) | [Merge two batches](../examples/paired_stats.mojo) |
| Nonnegative observation weights | [WeightedStats](../src/datastructures/weighted_stats.mojo) | [Compress repeated observations](../examples/weighted_stats.mojo) |
| Exact trailing membership | [RollingVariance](../src/datastructures/rolling_variance.mojo) | [Expire a two-sensor row](../examples/rolling_variance.mojo) |
| An approximate percentile | [PSquareQuantile](../src/datastructures/p_square_quantile.mojo) | [Estimate two 90th percentiles](../examples/p_square_quantile.mojo) |

## Coordinates and rounding

The first two types support `update_all[width](x, y)`. Width is the
number of interleaved **observations** in one SIMD update. In the last
two types `[width]` is a parameter of the type and specifies the number
of independent **columns** in one row. All four default to one and also
accept 2, 4 and 8. Row methods take or return a `SIMD[.float64, width]`
value. Width one is Float64.

All mutations reject a nonfinite observation or weight with
`nonfinite_input`. Errors leave the logical state unchanged. Stream
counts may reach 2⁵³, the last point before consecutive integers cease
to be exactly representable in Float64. An insertion or merge past that
limit raises `count_overflow`. The rolling cap applies to live rows.
Nonfinite accumulated means, centered sums or total weights raise
`arithmetic_overflow`. Moment calculations require representable
intermediate results even when a final division could bring them back
into range. Subnormal values can lose accuracy and small contributions
can disappear entirely. A constant column and one whose centered sum
underflows to zero are indistinguishable to the correlation query.

Use public constructors and methods. Private fields support internal
invariants. The checks on mergeable state catch malformed counts and
nonfinite moments as `invalid_state`. They cannot reconstruct a history
from modified fields. A query with too few observations raises
`insufficient_samples`. Each `reset()` discards observations and retains
the original configuration. Methods return owned numbers or summaries
and never return references into the state.

## Merging and ingestion

`PairedStats()` and `WeightedStats()` start empty. A copy evolves
independently. `count()` returns the exact number of accepted pairs or
positive-weight rows. `merge(other)` adds a borrowed summary, leaving
the source unchanged. The empty stream is a two-sided identity. The
single-row `update` and all queries, merges, resets and copies take
constant time and space. Both types store a constant number of scalars.

For `update_all` the two borrowed spans must have the same length
(`length_mismatch`). Empty input has no effect. Width one continues the
serial order. At greater widths lane j processes j, j+w, … in the full
groups. The internal `_MergeableStats` trait supplies the combine operation
for one shared balanced reduction, also used by `RunningStats`. In each
round, combining adjacent blocks doubles the covered stride and preserves
the leftmost slot. Combine the reduced block into the previous state,
then process remaining pairs in order. All vector loads stay within each
span and require only element alignment. The loop touches n rows once
and makes at most w−1 internal merges when n ≥ w. Total time is O(n+1)
with O(w) temporary storage. Commit the working summary only on success.
The grouping can change rounding and whether intermediate values fit.

### Paired readings

`update(x, y)` adds one observation. `x_stats()` and `y_stats()` copy
the two [marginals](statistics.md). For n pairs let C be the sum of
(x−mean x)(y−mean y). `population_covariance()` returns C/n for n ≥ 1,
including zero for a singleton. `sample_covariance()` returns C/(n−1)
for n ≥ 2. `correlation()` needs at least two pairs and positive squared
deviations X and Y in the respective columns. Otherwise it reports
insufficient samples first, then `constant_sample`. Divide C by
√X · √Y and trim final rounding to [−1, 1]. Taking square roots before
multiplication avoids the larger or smaller intermediate X · Y.

Keep each mean as an anchor plus an offset. Adding a pair increases C
by the first reading's deviation from the old mean times the second
reading's deviation from the new mean. For two blocks of sizes n and m
with mean differences a and b, the correction to the sum of their
centered products is ab · n · m/(n+m). To see this, expand around the
combined means. The terms linear in each block's centered readings sum
to zero. Only the products of the two anchor shifts remain. Setting
a = b gives the same squared-deviation correction for a single column.
The [shared recurrence](../src/datastructures/statistics.mojo) returns
both factors for reuse. The [tests](../tests/test_paired_stats.mojo)
recenter in two passes and check every split of a translated input.

### Weighted readings

`update(x, weight)` accepts finite weights w ≥ 0. Negative values raise
`invalid_weight`. Both signs of zero leave the count and all moments
unchanged. Even a zero-weight row must have a finite reading.
`total_weight()` returns the accumulated mass, initially zero. `mean()`
and `population_variance()` require positive mass. With W = Σw the
mean is μ = Σwx/W and the variance is Σw(x−μ)²/W. A nonfinite quotient
also raises `arithmetic_overflow`. A single positive row has zero
variance. Sample corrections depend on the meaning of the weights
and are outside this API.

Keep the anchor of the heavier group. Let s be the smaller mass,
f = s/W and d the difference of the lighter and heavier means. The
offset increases by df. The correction to the two weighted centered
sums is d²s(1−f), by the same expansion as for paired blocks. Associate
the products to avoid forming either the square of a large d or the
product of the two masses. When the ratio is subnormal or rounds to
zero, compute the shift as (ds)/W. Empty groups contribute zero even
across a distance that overflows. [Tests](../tests/test_weighted_stats.mojo)
use explicit frequencies, independent weighted sums, sparse masks,
rescaled weights and an extreme ratio with representable shift.

## Trailing variance

Create `RollingVariance[width](k)` with 1 ≤ k ≤ 2⁵³ (`invalid_window`).
`capacity()` is the logical k. `len(window)` counts active rows.
`push(row)` automatically expires the oldest row if full. `evict()`
removes the oldest explicitly and requires a nonempty window. `mean()`
and `population_variance()` require at least one row. `sample_variance()`
requires two and uses the live count minus one. The window owns its two
stacks and moves as a unit.

Keep newly appended rows and their aggregate in the back stack. The
older front stack stores aggregates of all remaining suffixes in reverse
order. Its top describes the entire front. On expiry pop that top.
If the front is empty, scan the back backwards, skipping the row being
evicted, to rebuild the suffixes. Compute the proposed total by merging
the top with the incoming aggregate. Keep the original rows until this
total is finite. A rejected transfer discards the staged suffixes.
Discarding a spike drops its entire contribution without subtracting
two almost equal sums. A constant suffix consequently has zero variance
even after a large spike expires. [Tests](../tests/test_rolling_variance.mojo)
check every window, including repeated wraparound and explicit removals.

Each accepted row enters the back once, can transfer once and can leave
the front once. With dynamically grown stacks, successful updates take
O(w) amortized and O(kw) worst-case time. Each rejected update can also
cost O(kw). Length and capacity queries cost O(1), other queries and
construction O(w), reset at most O(kw). Storage is O(kw), grown on
demand and retained across resets. The back holds one vector per entry,
the front three. No lifetime sample index grows with the stream.

## P² quantiles

`PSquareQuantile[width](p)` requires a finite 0 < p < 1
(`invalid_probability`). `probability()` returns p. Each `update(row)`
increases `count()` by one. `estimate()` requires five rows. It first
returns the median of those five even if p differs from 0.5. Later it
returns the estimated p quantile in each column. Every operation and
the entire summary cost O(w) or less, independent of stream length.
Copies are independent. Changing order can change the answer and
there is no merge rule or guaranteed rank error.

Each column has five nondecreasing heights at strictly increasing
integer positions. Insert the first five rows into sorted prefixes.
The endpoints track the exact extremes. Insert each later reading after
equal heights by incrementing the positions of larger internal markers
and setting the final position to the new count. The three desired
interior positions start at 1+2p, 1+4p and 3+2p. Increment them by p/2,
p and (1+p)/2 respectively, retaining the rounding order of the
[reference](references.md#streaming-summary-panels). At very large counts
the desired positions can lose fractional increments.

Visit the interior markers from left to right. When the desired and
actual positions differ by at least one and a neighbor leaves space,
move one step toward the target. Interpolate the three adjacent heights
by a quadratic at the new position. If the result is outside the open
interval of neighboring heights, interpolate linearly toward the chosen
neighbor. Use a weighted sum if a difference overflows. Both rules
preserve height order. The gap test preserves position order. Columns
can proceed in parallel, while each marker depends on the left marker's
updated state. [Tests](../tests/test_p_square_quantile.mojo) check the
marker invariants, an increasing trace, ties and ranks on a fixed stream
against a sorted copy.

## Background and verification

CLRS, fourth edition, Appendix C gives the expectation and variance
identities. Chapters 10 and 16 provide the stack and amortization
arguments. P² uses the marker rules in Boost.Accumulators. The pinned
Mojo standard library supplies List storage, sorting, span access, SIMD
masks, arithmetic, finite checks and square roots. The streaming state
machines are Kiln operations. See the [comparison protocol](references.md#streaming-summary-panels)
and [wave review](f-series/review-wave06.md) for coverage and timing.
