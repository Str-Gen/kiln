# Weighted tails

[Cut example](../examples/weighted_tail_cut.mojo) · [Stable sorted model](../tests/test_weighted_tail_cut.mojo) · [Reference procedure](references.md#boostaccumulators-weighted-tails)

Use `WeightedTailStats(capacity, upper=True)` to retain the largest
observations of a stream. The default retains the smallest. Capacity
counts rows, even if a single row carries most of the weight. With
weights 1, 2, 4 and 1 on values 80, 20, 20 and 10, an upper cut at
0.75 needs two units of mass. It crosses the **first** 20, at rank
two. Keeping just one row would give an error.

## Stream and ownership

`update(value, weight=1)` checks the value and weight for finiteness
and rejects negative weights. Even a zero weight requires valid input.
It then skips zero weights. Each positive observation has a unique
zero-based index in arrival order. The total includes evicted and
discarded weights. `count()` includes every positive row and `len`
counts only those retained. `total_weight()` rounds the exact total
once, returning positive infinity on overflow. All three are O(1)
and start at zero.

Capacity must be positive with an addressable byte extent. Invalid
capacity, nonfinite values, negative weights and count overflow
raise `StatisticsError.invalid_window`, `nonfinite_input`,
`invalid_weight` and `count_overflow`, respectively. Failed updates
leave all fields unchanged. `reset()` clears the stream in O(1+r)
for r retained rows, preserving side and capacity. Stream copies and
snapshot copies have independent storage and cost O(1+r). Subsequent
updates, reset or source destruction cannot invalidate a snapshot.

## Exact mass and ties

`snapshot()` returns a `WeightedTailSummary`. It supports the same
size and weight reads. For a finite binary64 probability 0 < p < 1
and exact total W, the target is pW from below or (1−p)W from above.
`cut(p)` returns a `WeightedTailCut` with the first value whose
inclusive cumulative weight reaches the target, its full weight,
original index and one-based rank from the chosen side.
`quantile(p)` returns that value. Both return independent values.
An invalid p raises `invalid_probability` before any lookup. An empty
or insufficient cache raises `insufficient_samples`. A full cache
covers every valid probability when all positive rows still fit.

A max heap on (oriented value, index) retains the r nearest rows,
with earlier arrivals preferred on equal values including signed
zeros. By induction the root is the least preferred retained row.
Once full, only a new row preceding the root can enter the selected
prefix. One sift restores the invariant. This uses the binary heap
of CLRS, *Introduction to Algorithms*, fourth edition, chapter 6.
Construction and discard take O(1). Retaining a row costs amortized
O(log(r+2)), with an occasional O(r) list move. A full heap needs
no growth. Storage is O(capacity) even after a reset.

A snapshot heap-sorts an owned copy, then scans the retained weights
once. It builds an increasing lookup array allowing duplicates. For
each prefix mass S store the binary64 floor of S/W, or the negative
binary64 ceiling of (W−S)/W for upper tails. A binary search for the
first entry ≥ p or ≥ −p is therefore exact over representable p.
This also works if 1−p would round to one or W rounds to infinity.
Snapshot creation costs O(1+r log(r+1)) time and O(1+r) storage.
Each cut or quantile costs O(1+log(r+1)) time and O(1) scratch.

All binary64 weights have integer coefficients in units of 2⁻¹⁰⁷⁴.
The exact total needs at most 2,161 bits for 63 count bits. Remove
the common power of two for the lookup scan. When the scaled total
fits in 53 bits, a fused residual gives the direction of the division
error. Otherwise integer division gives both quotient and remainder.
This reuses the [sampling grid](law-sampling.md) with a compile-time
choice of rounding. The fixed precision and count limits bound scratch
and per-weight arithmetic independently of r.

The pinned stdlib supplies stable sorting for the test model.
[Unit-weight tails](streaming-tails.md) cover the unweighted case.
The weighted cut uses exact products of binary64 inputs. For example,
binary64 0.1 times ten exceeds one in exact arithmetic, so masses
1 and 9 put that lower cut on the second row.

## Whole-row mean

[Example](../examples/weighted_tail_mean.mojo) · [Integer and cancellation tests](../tests/test_weighted_tail_mean.mojo)

`summary.whole_mean(p)` includes the full weight of every row
through the cut, even when only a fraction of that last row would
reach the target. For rank k compute Σ wx / Σ w on that prefix.
The result is a convex combination and finite. Round once to
nearest binary64, ties to even. Exact zero becomes positive zero.
A nonzero negative result rounding to zero keeps its sign. The same
probability and cache checks as `cut` apply. Cost is O(k+log(r+1))
with O(1) bounded scratch for binary64 and machine counts.
The query borrows the snapshot and returns an independent scalar.

Each term is split into at most three signed base-2⁶⁰ digits in
units of 2⁻²¹⁴⁸. A product needs at most 4,196 bits. With the count
limit each bin stays inside signed 128-bit range before carrying,
and 72 bins suffice after carrying. Divide the resulting signed
integer by the prefix weight coefficient with scale 2⁻¹⁰⁷⁴ and
round directly on the destination grid. Thus both sums can exceed
binary64 and the numerator can cancel to a single low bit.
Equal endpoint values imply a constant sorted prefix, allowing an
early return.

## Associated variates

[Paired columns](../examples/weighted_tail_variates.mojo) · [Stable permutation tests](../tests/test_weighted_tail_variates.mojo)

`WeightedTailStats[d]` retains d additional binary64 columns.
The default d = 0 keeps the scalar API. For d > 0 supply
`variates=` on every update as a fixed-size `Array[Float64, d]`.
All columns must be finite even on zero-weight and discarded rows.
Each selected row owns a copy, including across heap moves and
snapshots. At fixed d all stream bounds above apply. Counting d,
multiply the space, copy, validation and row movement bounds by
1+d. Scalar lookups still use one key per row.

`summary.variate_means(p)` returns a new array of whole-row means,
each computed on the same prefix as `whole_mean`. With
`relative=True` divide each column's exact weighted sum by the
exact weighted sum of the sample values. Round the quotient once.
An exactly zero sample sum raises `zero_tail_mean` in relative
mode. An infinite rounded ratio raises `arithmetic_overflow`.
Absolute means remain available in either case. Cut errors take
precedence. Queries take O(dk+log(r+1)) time for k included rows,
O(d) output and O(1) bounded arithmetic scratch.

## Coherent interpolation

[Example](../examples/coherent_tail.mojo) · [Expanded integer rows](../tests/test_coherent_tail.mojo)

`coherent_mean(p)` and `coherent_variate_means(p, relative=False)`
use only the requested mass of the final row. All earlier weights
are included in full. At exact crossings these results agree with
the whole-row methods. The same validity, error, ownership and
cost bounds apply. Columns follow the same stable order as their
parent observations, including when a tie straddles the boundary.

Write p = P/2ᵇ in lowest terms and measure weights and values
in units of 2⁻¹⁰⁷⁴. Set T = WP or W(2ᵇ−P) for the upper tail.
If S is the total before the cut and A is a weighted dot product
on that prefix, use the integer numerator

    A × 2ᵇ + x × (T − S × 2ᵇ)

for crossing value x. The remainder is strictly positive and at
most the final weight times 2ᵇ by the definition of the cut.
Divide by T and restore the value unit for absolute means, or
divide column and sample numerators for relative means. All
intermediate work is exact. Even a target below the smallest
subnormal has a nonzero denominator. At most 1,074 additional
scale bits are required.

## Indexing repeated means

Pass `index_means=True` to `snapshot` for repeated means over a
fixed stream. This requests an additional O((d+1)r) scan and up to
(d+2) binary64 values per retained row. Keep the default off if
only cuts or a few means are needed. Both settings have identical
results, errors and worst-case bounds. For eligible prefixes the
sample mean needs just the binary search and constant arithmetic.
Associated means need an additional O(d) for the returned values.
A failed exactness check falls back to the full calculation.

Only build the index if the total is finite and fits in 53 bits
after removal of the shared power of two. This guarantees exact
partial masses. Store the leading run for which every dot product
is also exact. A nonzero binary64 product has at most 106 bits of
precision. Reject magnitudes below 10⁻²⁸⁰ so an inexact product
cannot hide its low bits by underflow in the fused residual test.
For an addition, subtract the larger-magnitude operand from the
rounded sum and check that the other operand is recovered exactly
(the FastTwoSum identity). Reject all nonfinite intermediates.
Apply the same checks to fractional mass, complement, remainder
and boundary contributions at query time. Successful queries
therefore divide exact operands with just one final rounding.
