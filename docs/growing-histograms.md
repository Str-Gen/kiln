# Growing histograms

A `GrowingAxis` is a [binning axis](mixed-histogram.md)
that can admit a new coordinate by adding bins at one
end. Existing coordinates keep their meaning. There
are no separate flow cells. The classifier's
`index(x)` never changes the axis. It returns −1 below
an ordered axis and the current length above it or for
an unknown label.

`update(x, limit)` mutates the axis and returns
`AxisGrowth(index, shift)`. The new index always refers
to the updated layout. Positive shift means prepend,
negative means append. A previous bin j moves to
j + max(shift,0). A known coordinate gives zero shift.
Require the resulting number of bins to fit the limit
or raise `HistogramError.storage_bounds`. Concrete axes
default to `Int.max` for direct updates. Every error
leaves the axis unchanged. Copies classify and grow
independently.

## E333 · Integers and extensible storage

`GrowingIntegerAxis(low, high)` represents the integers
in [low,high). Reject an empty, descending or oversized
interval with `invalid_axis`. Use `low()`, `high()`
and `len(axis)` for the endpoints and bin count. Each
operation takes constant time and space. To admit x,
replace the bounds by min(low,x) and max(high,x+1).
Reject `Int.max` with `storage_bounds`, since it has
no representable exclusive upper endpoint. Check the
extent in 128 bits before subtracting native indices.

### Storage and transactions

`GrowingHistogram[A, P](axis, limit)` takes ownership of
an A and starts with B empty cells for its current bins.
Move the axis or pass an explicit copy if needed. P is
a [HistogramAccumulator](multidimensional-histograms.md#accumulators-and-errors),
defaulting to `CountBins`. Choose a hard bin limit to
bound expansion on distant coordinates. Construction
requires B ≤ limit and reserves arithmetic room for
doubling either list, so limit ≤ floor(`Int.max` /
(2 max(1,cell bytes))). Otherwise raise `storage_bounds`.
Require sufficient memory.

| Operation | Contract |
|---|---|
| `len(h)`, `h.limit()` | Current and maximum numbers of cells in O(1). |
| `h.axis()` | Return an independent snapshot for the cost of one axis copy. |
| `h.index(x)` | Perform one nonmutating lookup, including sentinel results. |
| `h.at(j)` | Return a result by value. Raise `invalid_index` unless 0 ≤ j < B. |
| `h.fill(x, amount)` | Add in input order and return the index and shift. Even a zero amount registers x. |
| `h.fill(x)` | Use the policy unit. |

First ask P to calculate the new cell from the old value
or from an empty cell. Only after that succeeds does a
missing coordinate trigger an axis update. The remaining
storage operations cannot raise a typed error. Thus even
an invalid weight for a new coordinate has no effect.
No input aliases or cell references escape. Prior indices
must be adjusted after each prepend.

Store lower extensions in reverse order in one list
and the starting interval plus upper extensions in a
second. If the first list has length s, bin j uses
slot s−1−j for j < s and slot j−s of the second list
otherwise. A prepend increases s and each old j by the
same amount. Hence neither logical slot changes.

With constant-cost cells, construction and copying
take O(1+B) work and space plus axis costs. A read takes
O(1). Beyond classification and axis update costs, adding
g bins takes O(1+g) amortized and O(1+B+g) worst case.
The pinned standard library's `List.resize` at least
doubles insufficient capacity. Geometric reallocation
therefore moves O(1+B) elements over all growth up to
size B, including the initial cells. This is the dynamic
array argument of *Introduction to Algorithms*, 3rd
edition, section 17.4.

Run `pixi run test-growing-integer` for [dictionary and
transaction checks](../tests/test_growing_integer.mojo)
and `pixi run example-growing-integer` for
[temperature counts](../examples/growing_integer.mojo).

## E334 · Fixed-origin regular growth

`GrowingRegularAxis(origin, step, bins)` starts at grid
indices 0 through bins−1. For absolute grid index k use

```text
edge(k) = round_to_binary64(origin + k × step)
```

A fused multiply-add computes that value with one
rounding. The half-open bin starts at this edge and
ends at the next. Growth changes only the range of
indices, so it leaves every old edge fixed. In the
public API, `edge(i)` takes an index relative to the
current first edge. Require 0 ≤ i ≤ B or raise
`invalid_index`. `step()` returns the nominal step.
The difference of rounded consecutive edges can vary.

Require 1 ≤ bins ≤ 2⁵¹, a positive finite step, finite
endpoints and |origin| ≤ 2⁴⁹ step. Otherwise raise
`invalid_axis`. Throughout growth require |k| ≤ 2⁵¹
for both ends. These conservative bounds ensure strict
ordering. The exact magnitude of any edge is at most
(2⁵¹+2⁴⁹) step. For normal results the maximum rounding
error is at most 2⁻⁵³ times this magnitude, or 5/16 of a
step. In the subnormal range the sum is exact since both
inputs are integer multiples of the smallest subnormal.
Thus adjacent finite edges remain distinct.

`index(x)` returns B for NaN. `update(x, limit)` rejects
nonfinite x with `invalid_axis`. Exceeding the grid,
the limit or the finite endpoint range raises
`storage_bounds`. For both operations a floored quotient
suggests an index. Accept only if both edge comparisons
succeed. Otherwise bisect between a lower edge ≤ x and
an upper edge > x, preserving that invariant until they
are consecutive. This also handles overflow of x−origin.
Indexing takes O(log(1+B)) worst-case time. An update
takes at most 52 bisections over the bounded grid.
Other operations use O(1) time and the axis O(1) space.

Run `pixi run test-growing-regular` for [edge scans and
relocation](../tests/test_growing_regular.mojo) and
`pixi run example-growing-regular` for
[latency bins](../examples/growing_regular.mojo).

## E335 · Categories in first-seen order

`GrowingCategoryAxis[K]()` starts empty. Alternatively
pass a span of initial labels to copy in order, rejecting
duplicates with `invalid_axis`. Require copyable hashable
keys with stable equivalence and equal hashes for equal
keys. For a fixed set of labels that only supports equality,
see [CategoryAxis](mixed-histogram.md#e293--heterogeneous-coordinates).

`index(x)` returns the insertion index or B on a miss.
`update(x, limit)` appends a copy only on first sight,
so existing indices stay valid and updates never prepend.
`label(i)` returns a copy of that first representative
or raises `invalid_index` outside [0,B). A miss at the
size limit raises `storage_bounds`. The pinned `Dict`
uses signed 32-bit insertion-order slots, doubling its
power-of-two table above 7/8 occupancy. Limit the number
of labels to 7 × 2²⁸ so every slot index fits. As always,
require sufficient memory for labels and table storage.

A list records insertion order and a dictionary maps
each label to its position. Adding a missing label writes
the same old length to the dictionary and the new list
slot. The two containers each own their keys. With unit
hash, comparison and copy costs, space and copying cost
O(1+B) plus key data. Length and label access take O(1).
Lookup is expected O(1), worst O(1+B). With dispersed
hashes, update is expected amortized O(1) and construction
expected O(1+B). Adversarial collisions can take O(1+B²)
for a rehash or for the whole construction. Geometric
growth bounds the sum of those rehash costs by a
geometric series in the squared capacities.

Run `pixi run test-growing-category` for [forced
collisions and ownership](../tests/test_growing_category.mojo)
and `pixi run example-growing-category` for
[event counts](../examples/growing_category.mojo).

## E336 · Atomic batches

`h.fill_all[w](xs)` applies one unit for each borrowed
coordinate. Supply a parallel span with
`h.fill_all[w](xs, amounts)` for policy-specific amounts.
Reject a length mismatch first with `length_mismatch`.
Empty inputs leave h unchanged. On success return
`BatchGrowth` with the number of bins `prepended` and
`appended`. To find an old index in the new layout,
add `prepended` once. The result describes all extensions,
even when both ends grew.

Use width 1, 2, 4 (default), 8 or 16. Work on an
independent copy, preserving input order and reporting
the same first error as successive calls of `fill`.
Commit the resulting state only on success. A width-one
call, a short span, a category axis or a user-defined
axis uses scalar insertion. No borrowed input escapes.

For the supplied integer and regular axes, wider calls
first compute extrema from whole groups and a scalar
tail. Try the two extreme coordinates on a temporary
axis. When both fit, monotonicity ensures all intermediate
coordinates also fit, and the endpoints are independent
of arrival order. Build the final layout in one new
list. Place each old bin j at j + prepended, and use
this list as the new upper storage with no lower
extension. This removes a side test on each update.
An invalid coordinate or size instead triggers scalar
replay so an earlier policy error still wins.

Subtract the final integer low bound in parallel, or
estimate regular bin indices and check both boundaries
in every lane before converting to integers. Retry
ambiguous groups by scalar lookup. Commit lane effects
in arrival order, including repeated indices. Only
for unit counts under `CountBins`, a whole group in one
bin uses one checked add of w. Monotonicity ensures
overflow exactly when the individual adds would fail,
with no other error possible in this admitted group.
Fill the trailing partial group
through the same scalar API.

For n inputs, B original cells and g additions, allow
O(1+B+g+n) work plus axis copying, classification, growth
and policy costs, and O(1+B+g) temporary cells plus
axis storage. The existing table copy can dominate
small batches. Empty costs O(1). The bound on admitted
keys and the constant maximum number of bisections
apply unchanged.

Run `pixi run test-batch-growth` for [ordered and
transactional checks](../tests/test_batch_growth.mojo)
and `pixi run example-batch-growth` for
[rebasing a saved index](../examples/batch_growth.mojo).
