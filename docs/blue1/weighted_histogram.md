# D18 · Weighted variable-width bins

[Example](../../examples/weighted_histogram.mojo) · [Native contracts](../../tests/test_weighted_histogram.mojo)

`WeightedHistogram(edges)` copies B+1 finite strictly increasing
Float64 edges for B≥1 half-open bins. Like [VariableHistogram](variable_histogram.md),
`index(x)` returns −1 below the first edge, B at or above the last,
and otherwise the regular bin beginning at the greatest edge ≤ x.
Require finite coordinates here. `len(h)` excludes both flows.
`h[i]` reads a regular bin only. `underflow()` and `overflow()`
read the flows. Each returns a `WeightTotals` value containing
`sum_weights` and `sum_squares` (the sum of individual squared
weights). Both sums start at zero. There is no borrowed storage.

`fill(x, weight=1)` accepts signed finite weights including zero.
`merge(other)` borrows a histogram with numerically identical edges
and adds all regular and flow totals. Reject incompatible axes,
nonfinite inputs, a nonfinite squared weight or nonfinite intermediate
sum before publishing any change. Construction rejects nonrepresentable
storage. Ordinary allocation failure follows List.

Construction and independent copy take O(B) time and storage. Queries
returning bins or length take O(1). Classification and fill cost
O(log(B+1)) worst case with O(1) scratch. Merge takes O(B) time and
O(B) scratch to prepare a complete replacement. Comparisons, indexed
updates and compensation are scalar.

## Numerics and review

The B19 upper-bound search and edge checks are shared. Each owner
copies only live edges, avoiding the spare capacity of an oversized
input. Original VariableHistogram classification of nonfinite values
is preserved. The weighted variant checks finiteness before searching.

Maintain a running high sum and correction separately for weight and
square. For addition t = s+x, add (s−t)+x to the correction if |s|≥|x|
and (x−t)+s otherwise. In round-to-nearest binary64 the larger-first
subtraction recovers the small residual of this addition in ordinary
finite range. The correction itself rounds. On merge, add both terms
of each incoming sum. Prepare both new sums before writing a bin
and all bins before publishing a merge. Compensated addition
still depends on rounding order. Expect absolute error to scale
with the magnitudes of terms, even if the answer is small. A weight
square can underflow to zero. Do not enable floating-point reassociation.

For 5,000 signed dyadic samples (seed 1801), an equality scan of
edges, B19 lookup and independent bucket Lists agree exactly with
single-pass and merged values. These scaled sums fit the exact integer
range. Probe both directions of cancellation around 1e16 and loss
of a tiny square. For 10,000 weights of 0.1, allow absolute errors
5e−13 at 1000 and 8e−14 at 100, a few binary64 ulps covering decimal
conversion, multiplication and final rounding. At 2e32 allow 4e16,
just over one ulp. An overflowing final flow leaves earlier regular
bins unchanged. See the [Boost replay](horizon.md#d18).
