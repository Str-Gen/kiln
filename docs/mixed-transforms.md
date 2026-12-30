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

## E375 · Transfer a permuted table

Use `h^.permute[2,0,1]()` to consume a rank-three
table, retaining every stored cell and flow. Supply
every dimension exactly once at compile time. The
result type is `type_of(h).Selection[2,0,1]` in this
example. The call consumes the original even on error.
Use [projection](mixed-histogram.md#e296--project-or-reorder-axes)
when retaining the input or dropping dimensions.

Copy the classifiers with their current windows and
flags. Transfer the underlying list to the new checked
layout and move each summary to its new position.
There is no merge, even with an order-sensitive policy.
A storage validation failure raises `storage_bounds`.
Permuting a valid shape preserves the product of its
extents, including zero.

Every physical coordinate has one unique image in
the permuted shape. Decode an old row-major offset
by successive quotient and remainder. Weight each
coordinate by the destination stride of that axis.
The resulting map is bijective, hence decomposes into
disjoint cycles. Carry one cell along a cycle, saving
its successor before writing and marking each old
position visited. Stop when the start position is
reached. No other cycle needs a saved value from this
one. Empty shapes and physically unchanged layouts
skip the cycles.

For s cells and rank r, use O(r(1+s)) time plus axis
copies. The result uses the original cell allocation.
Temporary storage costs O(r) metadata, a constant
number of cells and at most ceil(s/64) bitset words.
See the [channel-major example](../examples/mixed_permutation.mojo)
and [allocation and cycle tests](../tests/test_mixed_permutation.mojo).

## E376 · Merge compatible tables

For the same mixed table type, `a.compatible(b)` checks
classifier equality, original windows, grouping, bin
counts and stored flow flags. Equal shapes alone do
not determine how samples were classified. An unchanged
full-window slice is compatible with the original.

Each axis must conform to `Equatable` for these operations.
Integer axes compare both endpoints. Floating regular axes
compare original bounds and bin counts, grouping, window
and default flows, all in constant time. Variable axes
compare every edge and category axes compare every label
in order, in O(B) comparisons for B bins. Floating
comparison uses exact equality with signed zeros equal.
For a custom classifier, equality must guarantee matching
classification. Other mixed operations continue to accept
axes without equality.

`a.merged[w](b)` creates an independent copy of a.
Reject incompatible axes with `invalid_axis` before
copying cells. Combine each left summary with the
corresponding right summary in that order. Include flows,
allow self-merge and return an empty cell array when
the compatible layouts are empty. Any merge failure
abandons the result. Neither input is mutated. Use
the E373 widths and checked additions. Matching metadata
makes physical offsets coincide, so each output cell
has exactly one pair of contributors.

Compatibility costs O(r) plus classifier comparisons.
Merging costs O(r+s) time and space plus classifier
comparison and copying. See [shards](../examples/mixed_merge.mojo),
[merge failures](../tests/test_mixed_merge.mojo) and
[ordered summaries](../tests/test_mixed_histogram.mojo).

## Contiguous suffixes

When the source and destination strides agree on
the trailing axes, collapse that entire suffix into
one block. Singleton axes contribute no offset.
The remaining nontrivial target strides are multiples
of the block length. Divide them by that length and
run the E375 cycle algorithm over block numbers.
For multi-cell blocks, exchange the starting block
with each subsequent block in the cycle. This leaves
the next carried block at the start, then the last
exchange puts its final value there. Only one visited
bit per block is needed. The pinned standard library's
`std.utils.fast_div.FastDiv` provides the repeated
unsigned quotients by the fixed positive axis sizes.
The coordinates and their weighted offsets all fit in
Int because the original nonempty layout fits.

For E373 and E374 with a one-cell suffix, contiguous
members of a group feed a single local accumulator.
Advance to the next group by its actual member
count. In particular a partial group never consumes
the adjacent overflow bin. The checked count fold
can sum several lanes at once because no nonnegative
partial sum exceeds the full exact total. Other
policies retain the original order of each merge.
