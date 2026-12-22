# D22 · Occupied cells in a sparse histogram

[Example](../../examples/sparse_histogram_2d.mojo) · [Native contracts](../../tests/test_sparse_histogram_2d.mojo)

`SparseHistogram2D(rows, columns)` copies two IntegerAxis values with
the same coordinate and logical flow conventions as
[DenseHistogram2D](dense_histogram_2d.md). It starts empty and never
forms the product of the dimensions. `row_axis()`, `column_axis()`
and `shape()` include the same axis information as the dense table.
`len(h)` is the number of nonzero cells. `capacity()` reports physical
hash slots, including tombstones and empty slots.

`count(row,column)` reads a logical cell, with zero for an absent
pair. `set_count(row,column,count)` replaces a logical count, removing
any entry when count is zero. Both reject indices outside the logical
axes plus flows. `fill(x,y,count=1)` classifies raw coordinates and
increments one cell. Zero increments leave storage unchanged. Invalid
indices, unrepresentable capacity or UInt64 overflow raise without
changing the logical contents. Allocation follows List.

`occupied()` borrows the table for iteration in unspecified order.
Each `HistogramCell` is an independent value containing row and column
indices and the positive count. An empty table yields none. End the
cursor before mutating, moving or destroying the owner. Previously
returned cell values and copied tables stay independent.

## Proof and review

Use the linear-probing HashMap (CLRS 4th ed., §11.4) with the pair
of logical indices as key. Only insert a positive value. Writing
zero removes a live key, and a checked increment cannot wrap to
zero. A probe stops at a never-used slot. Tombstones preserve
reachability. The iterator visits each physical slot at most once
and returns a value exactly for occupied optionals.

For k live cells the table has at most max(8,8k) slots. Growth
doubles on crossing half full. After a successful removal at one
eighth full, halve any table larger than eight. This restores
one quarter occupancy, so another resize needs a linear number
of edits. Rebuilding at three quarters used also needs a linear
number of new occupied slots since the previous rebuild. Allow
O(k+1) space including any replacement table. Copying, full
iteration and destruction take O(k+1) time. Cursor storage is O(1).
Any single next call can scan the whole table.

Assuming well-distributed hashes, lookup takes expected O(1) and
edits expected amortized O(1). A rebuild takes expected O(k+1).
Under collisions a probe can cost O(k+1) and a rebuild O(k²+1).
The constructor and queries of shape, axes, length and capacity
take worst-case O(1).

Test a 5 by 8 grid against dense counts and a Dict of unique
occupied cells after 4,096 edits (seed 2201). On a domain with
Int.max physical choices per axis, 4,096 distinct cells use 8,192
slots. Erasing all leaves eight. Keep copies and cell snapshots
through this sequence. Test extreme flows, invalid indices and
an increment beyond UInt64.max. See the [external replay](horizon.md#d22).
