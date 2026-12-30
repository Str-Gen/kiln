# Mixed histograms

[Axes](../src/datastructures/mixed_axes.mojo) · [Boost.Histogram panels](references.md#boosthistogram-mixed-axes)

## E293 · Heterogeneous coordinates

For [regular floating axes](multidimensional-histograms.md), a
`Histogram[rank]` uses the same coordinate type in every dimension.
Use `MixedAxes` when coordinates or classifiers differ. For example,
the [service example](../examples/mixed_axes.mojo) classifies an
integer day, a floating latency and a string together.

```mojo
var axes = MixedAxes((
    IntegerAxis(1, 32),
    VariableAxis([0, 10, 50, 100, 500]),
    CategoryAxis[String](["api", "worker"]),
))
var bins = axes.indices((7, 50.0, String("worker")))
```

The result is [6, 2, 1]. Each coordinate goes directly to its
classifier. Integers retain their full precision. `MixedAxes` takes
ownership of a nonempty tuple in one move per axis. The type
parameter pack fixes the rank and maps the associated coordinate
types to a `Point` tuple at compile time. Repeated axis types are
independent. Use a one-element tuple for rank one.

- `bins()` returns an array of regular bin counts in axis order.
  `indices(point)` returns a new index array, including logical
  flow indices even if a flow is disabled. Neither retains its
  argument. For rank r allow O(r) work and output space plus
  the cost of the r classifications for a point. Axis lengths
  are captured once during construction.
- `source_axis[d]()` copies the original axis at zero-based
  compile-time position d. The compiler checks the position.
  Copying a tuple copies each underlying axis independently.

For B regular bins, use indices 0 through B−1. Ordered axes
return −1 below the range. All axes return B for high or unknown
values. Floating axes put NaN there too. The upper endpoint
stays excluded even when overflow storage is disabled.

| Classifier | Coordinate and bins | Worst-case cost |
|---|---|---|
| [IntegerAxis](blue1/integer_histogram.md) | Int, one per integer in [low, high) | O(1) |
| [HistogramAxis](multidimensional-histograms.md) | Float64, regular half-open bins | O(1) |
| VariableAxis | Float64, consecutive half-open edge pairs | O(log B) lookup, O(B) construction and copy |
| CategoryAxis[K] | K, equality with labels in input order | At most B comparisons per lookup, O(B²) comparisons to validate and B copies to construct |

`VariableAxis(edges)` copies at least two finite strictly increasing
edges. Binary search finds the first edge greater than x. Its
predecessor is the desired bin. `edge(i)` reads a boundary for
0 ≤ i ≤ B in O(1). `CategoryAxis[K](labels)` copies distinct
labels. The first matching position is unique. An empty set
of labels classifies every value as overflow. `label(i)` copies
one label for 0 ≤ i < B. Require stable equivalence and account
for K's own equality, copy and storage costs. Both axes keep
O(B) elements independent of the source list's spare capacity.
Invalid definitions raise `HistogramError.invalid_axis` and invalid
accesses raise `invalid_index`.

A [BinningAxis](../src/datastructures/binning_axis.mojo) supplies
`Coordinate`, a compile-time `ordered` flag, a nonnegative length
and a pure `index(x)` following the same rules. Default flow
preferences store underflow for ordered axes and overflow for
all axes. Override `has_underflow()` or `has_overflow()` to
change a default. Operations must be stable under copying.

Run `pixi run test-mixed-axes` and `pixi run example-mixed-axes`.
The [tests](../tests/test_mixed_axes.mojo) include a custom parity
classifier, extreme integer positions, compact snapshots and
comparisons with the existing one-dimensional implementations.
The pinned standard library supplies heterogeneous tuples, arrays
and lists. It has no matching classifier family.

## E294 · Dense storage and flow bins

[Implementation](../src/datastructures/mixed_histogram.mojo) · [Example](../examples/mixed_histogram.mojo)

Construct `MixedHistogram(axes^)` from a `MixedAxes` value to
count observations in UInt64 cells. For weighted data write
`MixedHistogram[*type_of(axes).Axes, P=WeightedBins](axes^)`.
Both accept a second argument, one `FlowBins(underflow, overflow)`
per dimension. Supplying this array overrides the axis defaults.
The constructor consumes the axes even on failure. Flags are
copied. Neither construction nor lookup retains external borrows.

Use `bins()` for the regular shape, `shape()` for the physical shape,
`flows(d)` for the stored flags of a valid zero-based dimension,
and `len(h)` for the total number s of stored cells. Shapes cost
O(r) for rank r. Flags and length take O(1). All return snapshots.
Unordered underflow, a negative axis length or an invalid dimension
raises `HistogramError.invalid_axis`. Extents or nonempty products
that exceed the element or byte limits raise `storage_bounds`.

For B regular bins, each dimension has extent B+u+o where u and o
are the zero-or-one underflow and overflow flags. An empty category
axis with overflow enabled has one cell along that dimension.
Disable it for an empty table. An empty table drops every observation,
has no valid stored index and returns the accumulator identity for
`total()`.

- `indices(point)` returns logical indices just as for the schema.
  `at(indices)` requires every index i to satisfy −u ≤ i < B+o.
  It raises `invalid_index` on any missing or disabled slot.
  Otherwise it returns the accumulator's output snapshot.
- `fill(point, amount)` returns false for a disabled flow before
  validating the amount. Otherwise update one cell and return
  true. Omit the amount for the policy unit. Compute the new cell
  before replacing the old value. An error leaves the table unchanged.
- `total()` merges all s cells including enabled flows in row-major
  order, starting at empty. This preserves order for associative,
  noncommutative policies. Floating grouping may change rounding.
  A merge failure leaves all cells unchanged.

Each valid i maps bijectively to i+u in [0,B+u+o). Validate before
shifting to keep extreme invalid indices safe. Summing shifted
indices times [row-major strides](multi-array.md) gives one unique
slot. Any disabled flow makes the tuple unstorable, including at a
corner involving several dimensions.

Construction takes O(r+s) work and space plus axis moves. Copies
also copy each classifier. Point operations take O(r) work and
at most O(r) scratch plus classifier and policy costs. Total takes
s merges and constant scratch for fixed-size cells. The shared
[accumulator contract](multidimensional-histograms.md) supports
checked counts, compensated weight and square sums and user policies.

Run `pixi run test-mixed-histogram` and `pixi run example-mixed-histogram`.
The [tests](../tests/test_mixed_histogram.mojo) compare every valid
cell against stdlib Counter for all 32 flow combinations in three
mixed dimensions. They also cover the regular histogram overlap,
weight rejection, merge order, overflow, copies and empty storage.

## E295 · Window a dimension

The [midday example](../examples/mixed_slice.mojo) keeps three
hours and counts observations outside the window. Write
`var (s, lost) = h.slice[d, width](begin, end, mode)`.
The result owns its axes and cells independently. The source
is borrowed and remains usable on success or failure.

Select a zero-based dimension d at compile time. Require
0 ≤ begin < end ≤ current regular count. Empty windows, including
any request on a zero-bin dimension, raise `invalid_window`.
An unrelated zero extent gives an empty result and identity loss.
`bin_range(d)` returns the half-open interval of original bin
indices as a pair in O(1). An invalid dimension raises `invalid_axis`.

For future fills, use the original classifier and subtract the
new origin only inside its window. Nested windows compose by
adding their begins. This preserves edge rounding and label
identity even when slicing an already shortened axis. The result
keeps the previous flow flags. Other dimensions and their flows
are unchanged. For stored data the modes are as follows.

- `ExcludedMass.to_flows` is the default. Merge all cells below
  the window into underflow on an ordered axis. Merge all above
  into overflow. Unordered axes send both sides to overflow.
  Count old flows among the exclusions. A disabled destination
  sends its cells to lost.
- `ExcludedMass.discard` sends all exclusions to lost, including
  existing flow cells even for a full regular window.

Every source cell contributes to exactly one result cell or to
lost, the policy output of all discarded cells. Merge each group
in original row-major order. Checked count totals therefore
preserve mass whenever representable. Neither mode computes a
global total. A failed merge, including overflow in lost, discards
the provisional result and propagates the policy error.

At dimension d every prefix owns consecutive blocks, one per
physical position, of length equal to its stride. Prefixes and
suffixes are unchanged in the result. A kept block merges into
the corresponding complete destination block. For `CountBins`,
widths 2, 4, 8 and 16 merge independent lanes using only UInt64
alignment. A wrapped sum is smaller than the first addend in
exactly the overflowing lanes. Check all lanes before storing.
Width one (default), tails and other policies merge scalar
cells. Discarded counts can use the same checked group sum
as [projection](#e296--project-or-reorder-axes). No vector
crosses a block end.

For s source and t result cells the work is O(r+s) plus classifier
copies, as t ≤ s. The result owns O(r+t) storage plus copies of
the original axes, including their full label and edge lists.
Scratch beyond the result and policy temporaries is O(r+width).
Run `pixi run test-mixed-slice` and `pixi run example-mixed-slice`.
`test-mixed-histogram` also exercises an ordered custom merge.

## E296 · Project or reorder axes

Use `h.project[2,1](inner=True)` to retain axes two and one
in that order as in this [example](../examples/mixed_projection.mojo).
Supply a nonempty pack of distinct, in-range dimensions. The
compiler maps it to the result type, also available as
`type_of(h).Selection[2,1]`. Each selected axis is copied once,
keeping its original classifier, current regular window and flow
flags. All axes may be selected to permute the table. Use
`total()` for a scalar summary.

By default, merge every stored cell into the result slot with
matching retained indices. With `inner=True`, exclude every
source cell touching a flow bin, including on retained dimensions.
The result still has the same flow slots, initially empty in
this mode. An empty traversal returns an initialized table on
the selected axes, which can have positive size even if the
source is empty. Dropping a zero extent can expose an oversized
shape. Raise `storage_bounds` before allocation in that case.
Any merge error abandons the result. The borrowed input is
unchanged and subsequent fills on either table are independent.

Each dimension has a source stride and either its destination
stride or zero when dropped. Starting at the first included
coordinate, advance both offsets by these strides. Reset a
finished axis by subtracting its displacement. Inductively the
offsets are the dot products of the physical coordinates and
each stride vector. Each row visits the last dimension in order,
so every destination group sees its source cells in row-major
order, even under a permutation. If the destination stride is
one, the [slice kernel](#e295--window-a-dimension) can merge a
contiguous row. Specify `width=1` (default), 2, 4, 8 or 16 after
the dimensions. For a stride above one use scalar updates.

For zero destination stride, accumulate an entire row locally.
Merge general policies sequentially into the previous row's
result. With `CountBins`, accumulate full vectors lane by lane
using checked addition. Merge the lane sums into the previous
value, then process the scalar tail. All inputs are nonnegative.
Every intermediate sum in any order is bounded above by the
exact final sum. Overflow therefore occurs in either grouping
exactly when the result is out of range.

For r source axes, v visited cells and t result slots, the work
is O(r+v+t) plus selected axis copies for fixed-cost cells.
Skip singleton axes in the row counter. Each active axis wraps
at most once per two increments, giving a geometric bound on
the number of carries across all rows. Scratch is O(r+width).
The result owns t cells, selected classifiers and O(r) metadata.

Run `pixi run test-mixed-projection` and
`pixi run example-mixed-projection`. The tests include stdlib
Counter checks under all flow configurations, permutations,
repeated types, narrowed axes, singletons, projection chains,
empty storage, unsigned wrap and width tails. The ordered policy
test in `test-mixed-histogram` checks both coverage modes.
