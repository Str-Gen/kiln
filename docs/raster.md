# Checked grayscale rasters

[Source](../src/datastructures/raster.mojo) ·
[example](../examples/raster.mojo) ·
[tests](../tests/test_raster.mojo) ·
[driver](../benchmarks/raster.mojo)

Run `pixi run test-raster` and `pixi run example-raster`.
Coordinates use x then y, starting at zero. Rectangles are specified
by the left and top boundaries followed by width and height.

## C117 · Strided grayscale views

`GrayView(pixels,width,height,stride=…,offset=…)` borrows bytes.
The row step defaults to width. Negative stride supports bottom-up
storage. Check dimensions, the offset of logical (0,0), nonoverlap
and both extreme rows. Empty axes accept an offset through the
one-past-end position. Normalize unused row steps to zero. A
nonempty row is contiguous. A zero-width view yields height empty
rows, while a zero-height view has none.

`view[x,y]`, `row(y)`, `rows()` and `window(x,y,w,h)` preserve
the origin and mutability of the backing span. An iterator advances
one logical row at a time. Copies have independent positions.
Copies of a descriptor and all subviews alias the same cells.
Writes are visible through all aliases. Keep storage alive and
stable while any borrow is used. No operation copies pixels.

### Invariant and review

The leftmost byte of row y is offset+y·stride. When both axes
are active, require the first start in [0,len−width] and the
last in the same interval. Every intermediate start then fits.
Reuse the [matrix](dense-matrix.md) endpoint predicate with
allowances offset and len−offset−width. Dividing by height−1
before checking a signed step avoids forming an unchecked
product or the absolute value of Int.min. For multiple nonempty
rows, disjointness is equivalent to stride outside (−width,width).

A window checks each requested size against the remaining extent
after validating the start. Only a nonempty window computes a new
offset. Every row of the child is then a subspan of a validated
parent row. Cursors retain a copy of the descriptor and a row
number, including the exhausted value height. Construction, copying,
each check, index and row advance take O(1) time and space. A
full traversal visits height rows and width·height pixels with
no payload allocation. On 64-bit targets a view has a 16-byte
span plus four Int fields, and a cursor adds one Int.

Compare indexing with pinned Span and List access, checking
nested windows over every contained rectangle in 252 layouts
(width 0…6, height 0…5, padding 0,1,7 and both signs). Compare
the entire backing buffer after writes. Include malformed strides,
guard bytes, exhaustion, copies, reversed rows and empty axes
through Int.max. Separate negative compilation probes attempt
writes through an immutable row, an escaped local window and
resizing a list with a live iterator.

### Intel measurements

All three invalid uses failed compilation for the intended reasons
on Intel. The [GIL comparison](references.md#c117--checked-grayscale-views)
matched every one of 258,720 bytes. All 20 groups of timing checksums
also agreed. GIL's scan had the lower median in every group. The
driver times both subview selection and summing all pixels. This
comparison cannot separate iteration, code generation for the
sum and the extra bounds checks at window construction.

Throughout this chapter tables show median ns per operation
(MAD) on Intel CPU 3 over seven batches after two warmups
following the [Horizon protocol](horizon.md#verification-method).
The scan uses 17 rows with p padding bytes beyond the parent
width, one column wider than the measured window. Selected
sizes include the variable n=31 results.

| Row layout | Width | Kiln | Boost.GIL |
|---|---:|---:|---:|
| p=0 | 1 | 30.3 (0.014) | 17.9 (0.013) |
| p=1 | 1 | 30.3 (0.031) | 17.9 (0.0049) |
| p=31 | 1 | 30.3 (0.021) | 17.9 (0.032) |
| p=257 reversed | 1 | 30.3 (0.023) | 17.9 (0.005) |
| p=0 | 31 | 331 (9.7) | 54.8 (0.058) |
| p=1 | 31 | 211 (19) | 55.2 (0.047) |
| p=31 | 31 | 157 (0.031) | 55.9 (0.042) |
| p=257 reversed | 31 | 128 (5.2) | 56.8 (0.044) |
| p=0 | 65539 | 2.19e+05 (78) | 7.36e+04 (5) |
| p=1 | 65539 | 2.23e+05 (1.4e+03) | 7.36e+04 (11) |
| p=31 | 65539 | 2.24e+05 (4.8e+03) | 7.36e+04 (14) |
| p=257 reversed | 65539 | 2.19e+05 (4.7e+02) | 7.36e+04 (4) |
