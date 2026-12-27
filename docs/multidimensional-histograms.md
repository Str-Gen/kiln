# Multidimensional histograms

Use a `Histogram[rank]` to count points or a `Histogram[rank, WeightedBins]`
to track both the sum of weights and the sum of their squares. The rank
is known at compile time. Axis sizes and bounds can vary at runtime.

```mojo
from datastructures import Histogram, HistogramAxis, project_histogram

var x = HistogramAxis(4, 0, 4)
var y = HistogramAxis(2, -1, 1, underflow=False)
var table = Histogram[2]([x, y])
_ = table.fill([1.5, 0.25], 7)
_ = table.fill([-2, 0.25])
var row = project_histogram(table, [1])
print(row.at([1]))  # 8, including the x underflow
```

## Coordinates and bins

Each [regular axis](histogram.md) partitions [low, high). The bounds
and their difference must be finite, the interval positive and the
resolution sufficient for the bin count. `len(axis)` counts regular
bins. `axis.index(x)` returns a logical index in constant time.

| Coordinate | Logical index |
|---|---|
| Below low, including negative infinity | −1 |
| Low through the predecessor of high | 0 through B−1 |
| At or above high, positive infinity or NaN | B |

`underflow` and `overflow` default to true and independently control
storage. Inspect them with `has_underflow()` and `has_overflow()`.
Disabling a flow leaves classification unchanged, including at the upper
endpoint. `extent()` counts the physical slots. All axis operations take
constant space and time.

A histogram owns copies of its axes and a zeroed row-major
[MultiArray](multi-array.md). `shape()` copies physical extents and
`len(h)` is their product. Require positive rank and representable
element and byte counts. Construction and independent copying take
O(r + s) time and space for rank r and s stored cells. Even an empty
sample has storage. `axis(d)` returns an axis copy in O(1).

`indices(point)` classifies each coordinate, even when a flow is
disabled. `at(indices)` returns a snapshot and rejects any missing or
invalid slot. `fill(point, amount)` returns false and ignores the
amount if any coordinate needs a disabled flow. Otherwise it updates one
cell and returns true. The default amount is one. These calls use O(r)
work and at most O(r) temporary space. Each permitted coordinate shifts
by the underflow flag before applying the checked layout stride. This
maps every stored tuple to exactly one physical cell. No API retains
an input or exposes a borrow into the table.

## Batched observations

`fill_histogram[width](h, rows, amounts)` takes one **column** per point
and one row per axis. Use a [MatrixView](dense-matrix.md) with either
stride sign or a stable [DenseRows](sparse-products.md) provider.
Omit the amounts span for unit updates. The return value counts accepted
columns, including zero amounts. A zero-column input returns zero.
Dimension checks precede amount length checks and all updates.

Independent lanes classify up to 16 columns together. Updates then commit
in column order because two lanes may hit the same bin. If an update
fails, the accepted prefix is visible and the failing cell is unchanged.
The table may read the other coordinates in that block. Work is O(r(n+1))
for n columns with O(width) temporary values. Empty, unaligned and
noncontiguous inputs need no conversion.

## Projection and rebinning

`project_histogram(h, [2, 0])` retains axes 2 and 0 **in that order**.
Each selected zero-based axis must occur once, and at least one must
remain. Every source cell contributes, including enabled flow cells on
removed axes. A full permutation only changes the layout.

`reduce_histogram(h, windows, mode)` returns a new histogram in `.bins`
and a snapshot of mass discarded in `.discarded`. Supply a
[BinWindow](blue1/histogram_crop.md) for each axis and either one mode
or an array of modes. A window [begin, end) with factor f must fit the
regular bins and contain at least one complete group. Only full groups
remain. For example, [1, 6) with factor 2 retains [1, 3) and [3, 5).
Index 5 joins the high exclusions. This differs from the partial final
group of the two-dimensional integer crop.

- `ExcludedMass.to_flows` sends excluded mass to the corresponding
  flow when enabled. This is the default.
- `ExcludedMass.discard` drops exclusions on that axis, including its
  original flow bins. A disabled destination flow also drops mass.

A corner dropped by several axes contributes **once** to the discarded
summary. A subsequent fill applies the original floating-point classifier
and composes integer windows, preserving decisions near rounded edges.

Both transforms visit source cells in increasing row-major order. A
projection gives stride zero to removed axes. Reduction partitions each
last-axis row into a low exclusion, complete groups and a high exclusion.
The groups are disjoint and exhaust the row. Therefore every integer count
reaches exactly one output or the discarded sum. The cost is O(r + s +
r·s/c) for last extent c, plus output initialization. The first r covers
axis metadata and validation. Row addressing visits at most r axes for
each of s/c rows. Every remaining step consumes a cell or starts a
nonempty group. Output storage is at most O(r+s) and scratch is
O(r+width). All transforms leave the source unchanged, even on failure.

## Accumulators and errors

The default `CountBins` checks each UInt64 addition. `WeightedBins`
accepts finite signed Float64 weights and uses the compensated sums from
[WeightedHistogram](blue1/weighted_histogram.md). Squares and both
running sums must stay finite. Compensation limits roundoff. Regrouping
can still change the last bits. The [user policy test](../tests/test_histogram_nd.mojo)
shows the five `HistogramAccumulator` operations. Policies supply pure,
constant-cost value semantics, an empty cell with a two-sided merge
identity, a unit observation, an ordered update and merge, and a snapshot.
The bounds above assume these costs.

`HistogramError` distinguishes invalid axes, shapes, indices, storage size,
amount length, invalid weights, count or weight overflow, invalid projections
and invalid windows. `BinWindow` validates its arguments separately at
construction. Widths 1 (default), 2, 4, 8 and 16 are compile-time choices.
The [measurements](f-series/review-wave15.md) cover their costs.

## Run one example

| Task | Example |
|---|---|
| `pixi run example-histogram-nd` | [Point fills and flow bins](../examples/histogram_nd.mojo) |
| `pixi run example-histogram-batch` | [Weighted columns](../examples/histogram_batch.mojo) |
| `pixi run example-histogram-project` | [Permuted projection](../examples/histogram_project.mojo) |
| `pixi run example-histogram-reduce` | [Grouping with discarded mass](../examples/histogram_reduce.mojo) |
