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
