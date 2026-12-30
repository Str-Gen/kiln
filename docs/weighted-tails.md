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
