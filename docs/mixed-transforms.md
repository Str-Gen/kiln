# Mixed histogram transforms

Start with a [MixedHistogram](mixed-histogram.md).
An axis has regular indices starting at zero, plus
optional flow cells. Grouping and slicing keep the
source classifier. They change the interpretation
of the original regular indices. This preserves edge
classification, including for irregular floating
edges and label order on categorical axes.

## E373 · Exact groups

Use `h.coarsen[d, w](factor)` for a new independent
table. Choose a valid dimension at compile time. The
positive factor must divide the current regular bin
count, otherwise raise `HistogramError.invalid_window`.
An empty axis remains empty and keeps any overflow.
Keep both flow flags and both stored flows. Classify
a previously regular index j into j div factor.

The original window [first, stop) and stride g in
source bins are tracked per axis. The first is
initially zero and g is initially one. A complete
group multiplies the stride by the factor. Mapping
a raw index i within the window to (i−first) div g
therefore composes with previous groups. Slicing
advances the bounds by whole groups. `bin_range(d)`
reports the original half-open window while `bins()`
reports counts of groups. Projections carry both
the window and grouping with each selected axis.

The traversal visits each source cell once in
row-major order. Each coordinate along d represents
a contiguous suffix, merged into the corresponding
destination suffix. Thus each cell receives exactly
its contributing summaries in source order. Count
lanes at w = 1 (default), 2, 4, 8 or 16 merge independent
destinations with checked addition and a scalar tail.
Other policies use scalar merges. A failure abandons
the result and leaves the input unchanged.

For r axes and s stored cells, allow O(r+s) work and
space including the result, plus classifier copies,
assuming constant-cost cells. See the [hour blocks
example](../examples/mixed_coarsen.mojo) and [tuple
and edge tests](../tests/test_mixed_coarsen.mojo).

## E374 · Remainders and flows

`h.rebin[d,w](factor, remainder, mode)` returns a new
table and a snapshot of discarded mass. As in E373,
require a positive factor. Choose a `RebinRemainder`.

* `keep` (default) includes the last short group.
* `require_exact` raises `invalid_window` for a short
  group. Under the default flow mode the result then
  agrees with `coarsen` on success.
* `to_overflow` excludes the incomplete group. With
  no complete groups this leaves zero regular bins.

`ExcludedMass.to_flows` (default) directs excluded
high bins and old overflow to overflow, and old
underflow to underflow. Any missing destination goes
to the discarded summary. `ExcludedMass.discard`
discards all excluded cells including the old flows.
Flags are preserved. Other axes retain all stored
indices in either mode. A source with no regular bins
can still have flow summaries.

The clipped source endpoint is kept independently
of group width. Thus filling a sliced final group
never admits a formerly excluded high value. With
at least two groups, the second starts within the
original window, so the stride product fits in Int.
For one group store just the window length and for
zero groups store stride one. This also handles a
factor of `Int.max`. Use the E373 cost and ordering
rules. The discarded summary also merges in source
order. A merge error in either output abandons both.

See [the incomplete block](../examples/mixed_rebin.mojo)
and [policy and overflow tests](../tests/test_mixed_rebin.mojo).
