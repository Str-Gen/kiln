# D21 · Dense two-axis counts

[Example](../../examples/dense_histogram_2d.mojo) · [Native contracts](../../tests/test_dense_histogram_2d.mojo)

`DenseHistogram2D(rows, columns)` copies two
[IntegerAxis](integer_histogram.md) values and owns one zero UInt64
per physical cell. `row_axis()` and `column_axis()` return those
values. With R and C regular bins, `shape()` returns (R+2,C+2)
**including flows**. Empty axes are disallowed. Logical row indices
are −1 for underflow, 0 to R−1 for regular bins and R for overflow,
likewise for columns. All four combinations of simultaneous flows
occupy distinct corners.

`fill(x,y,count=1)` takes original coordinates and increments one
cell. `count(row,column)` and `set_count(row,column,count)` use
logical bin indices, including flows, as does `slot(row,column)`.
The slot is a zero-based offset into the independent row-major
snapshot from `counts()`. `bin_indices(slot)` inverts this mapping.
Invalid logical indices or offsets raise. Overflow raises before any
write. No borrow or live handle escapes. Copying produces an
independent table.

Construction, copying and snapshots take O((R+2)(C+2)) time and
storage. Check the physical product and byte count before allocation.
All other operations take O(1) time and storage. Ordinary allocation
failure follows the pinned List.

## Proof and review

Use direct addressing as in CLRS 4th ed., §11.1. Put W=C+2.
D17 reserves room for both flow indices. Require R+2 at most
floor(floor(Int.max/8)/W) before forming the product. For every
logical cell (i,j), i+1 and j+1 are valid physical indices, so
(i+1)W + (j+1) lies inside the buffer. Division by W and the
remainder recover the indices uniquely. Reads copy a UInt64.
A fill checks the remaining headroom before incrementing.

Prepopulate all cells with distinct values and compare with a
tuple-key stdlib Dict for 4,096 edits on each of 16 grids, seed
2101. Invert every offset, including all four flow corners.
Also check the nine cells of extreme one-bin axes, overflow and
the cases where either the slot count or its byte count cannot fit.
See the [external replay](horizon.md#d21).
