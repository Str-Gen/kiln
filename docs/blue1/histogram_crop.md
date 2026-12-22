# D24 · Crop and coarsen two axes

[Example](../../examples/histogram_crop.mojo) · [Native contracts](../../tests/test_histogram_crop.mojo)

`BinWindow(begin,end,factor)` specifies a nonempty half-open interval
of regular source **bin indices** with nonnegative begin and positive
factor. `len(window)` counts groups, including the last partial group.
`index(i)` maps any old logical index to a group, −1 below begin or
the group count at or above end. `source_range(g)` returns the original
interval for a regular group, raising for invalid groups. Window
operations and copies take constant time and space.

`crop_and_rebin(h, rows, columns, policy)` borrows a dense or sparse
two-axis histogram and takes one window per axis. Each window must fit
its axis. The result is a `HistogramCrop` owning a new dense `bins`
table and the UInt64 count `discarded`. The output uses zero-based
group numbers as coordinates. Map raw observations to original bin
indices before applying each window. [Marginals](histogram_projection.md)
work directly on the result table.

- `ExcludedMass.to_flows` sends values outside each window to the
  corresponding low or high flow on that axis, including old flows.
  A point outside on both axes thus reaches a corner. Discarded is zero.
- `ExcludedMass.discard` omits any cell outside either window, counting
  its mass exactly once in discarded. Output flow cells stay zero.

Reject invalid windows, unrepresentable result dimensions, any output
cell overflow or discarded-count overflow without changing h.
Allocation follows List. No storage is shared. Empty counts yield
an all-zero result. With S physical source slots and T result slots,
dense time is O(S+T). For a sparse source with k occupied cells it is
O(k+T+1). Both use O(T) result and O(1) scratch. An independent result
copy takes O(T) time and space.

## Proof and review

Apply the D23 direct-address partition to the pair of grouped
indices. For length L=end−begin, group count is floor(L/factor)
plus one for a nonzero remainder. This avoids overflow in ceiling
division. A valid group start offset is less than L, and clipping
its length before addition bounds the end even for factor Int.max.
Classify flows before subtraction. Every input cell maps to exactly
one result slot or the one discard accumulator. Thus output plus
discarded equals the original mass in mathematical integers even
if the grand total would exceed UInt64. Each individual sum must
fit, and partial results never escape.

Construct explicit group labels by walking the source bins. Refill
42 weighted coordinates over a 5 by 4 interior and all flow cells.
Test every nonempty pair of intervals, factors 1–6 and 1–5, and
both policies (9,000 combinations) on dense and sparse inputs.
Check every count and conservation through both projections.
Exercise near-limit windows, oversized outputs, corner collisions,
overflow inside a group and overflow of the discarded mass.
The [external replay](horizon.md#d24) covers full-sized groups.
