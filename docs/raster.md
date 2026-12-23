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

## C118 · Summed-area table

`SummedAreaTable(view)` snapshots a checked window into an owned
table of inclusive prefix sums. The default accumulator is UInt64.
Specify `.uint8`, `.uint16` or `.uint32` when the total fits.
Report the first overflowing cell in row order as (x,y). Reject
unrepresentable allocation sizes before computing them. No
failure changes pixels. Copies own independent storage and the
source can be released immediately.

`rectangle_sum(x,y,width,height)` requires a rectangle inside the
original window, with both axes checked even for zero area. Return
zero for an empty rectangle. Each query uses O(1) time and space.

Accumulate the running sum of each row. At (x,y) add its current
prefix to the value immediately above, or zero in row zero.
The two disjoint pieces cover precisely the inclusive top-left
rectangle. Guard additions with a comparison against the unsigned
limit minus the current row prefix. All
terms are nonnegative, so a failed row prefix also proves that
the inclusive prefix is too large.

A query subtracts left prefixes from right prefixes up to the
bottom edge and just before the top edge. Subtract the second
strip from the first. Each difference is nonnegative, even at
the accumulator limit. This order avoids adding two large prefix
values. One check and at most four table reads suffice. Construction
takes O(1+N) time and Nb payload bytes for N pixels and b bytes
per accumulator. Reject N>⌊Int.max/b⌋ and skip all loops on empty
axes. Working space beyond the table is constant.

Check all rectangles in 56 small reversed, padded views against
direct summation. Clear the source before querying. Use UInt16,
UInt32 and UInt64 on the same fixtures, UInt8 at the exact limit,
overflow in each addition and the UInt16 transition from 257 to
258 white pixels. Exercise invalid coordinates, empty queries
and independent copies.

The [GIL box-filter comparison](references.md#c118--summed-area-table)
matched 12,096 clipped square sums on Intel. The compiler rejected
a signed accumulator as intended. All C117 timing checksums repeated.
Below each width has 17 rows. The reversed view has 257 padding
bytes. At the largest width the table contains 8,913,304 bytes of
UInt64 payload. Construction includes one checked query and
teardown. Query timing alternates between two rectangles in a
reused table. It measures hot lookups and does not characterize
unpredictable access to a large table.

| Width | Build p0 | Query p0 | Build p31 | Query p31 | Build reversed | Query reversed |
|---:|---:|---:|---:|---:|---:|---:|
| 1 | 99.7 (1.1) | 5.08 (0.22) | 61.3 (0.32) | 3.14 (0.025) | 48.2 (3.2) | 2.59 (0.018) |
| 31 | 239 (1.3) | 2.45 (0.0068) | 239 (0.63) | 2.45 (0.0099) | 239 (0.63) | 2.78 (0.11) |
| 257 | 1.83e+03 (6.2) | 2.64 (0.19) | 1.83e+03 (2.4) | 2.98 (0.0065) | 1.85e+03 (4.5) | 2.45 (0.0071) |
| 4097 | 2.84e+04 (50) | 2.7 (0.14) | 2.84e+04 (63) | 2.57 (0.083) | 2.84e+04 (58) | 2.64 (0.0048) |
| 65539 | 4.58e+05 (6.6e+02) | 2.77 (0.14) | 4.69e+05 (5.2e+03) | 2.69 (0.16) | 4.59e+05 (5.4e+02) | 2.77 (0.061) |

## C119 · Separable convolution

`separable_convolution(image,horizontal,vertical)` returns a
fresh packed row-major Float64 image of the same dimensions,
including empty axes. Require two nonempty finite kernels.
Coefficient j samples at displacement ⌊length/2⌋−j, including for
even lengths. Accumulate in increasing coefficient order using
fused multiply-add. First convolve rows, then columns. Reject
nonfinite intermediate or output values. Preserve all inputs.

Choose `EdgeMode.zero` by default, `clamp` to repeat the nearest
boundary, or `reflect` to mirror around the endpoint sample without
repeating it. A singleton reflects to itself at every offset.
No rounding, clipping or kernel normalization is applied.

### Scalar baseline

Expanding the two sums yields the outer product of the kernels.
For clamp and reflection, extending a temporary row index
selects exactly the row whose horizontal convolution is needed.
For zero extension, the missing row would convolve to zeros.
Thus the two passes give the full two-dimensional convolution
in exact arithmetic. Floating-point evaluation fixes this order
and may lose relative accuracy through cancellation. Subnormal
terms may underflow. Invalid coefficients are rejected even for
an empty image. A failed second pass publishes no partial result.

Resolve in-range offsets by checking −position≤δ<n−position.
Only then form the coordinate sum. For reflection divide distance
beyond the crossed edge by n−1. Every completed traversal flips
the direction. The remainder is the distance from that endpoint.
This handles kernels wider than the image in constant time
without forming twice the image extent.

Let N be the image area and a,b the kernel lengths. After O(a+b)
validation, each output position needs a horizontal and vertical
sweep. Work is O((1+N)(a+b)), including at most N(a+b) fused
operations. Two packed buffers total 16N bytes, half returned.
The direct comparison model visits Nab coefficient pairs. Test
all 30 sizes with width 0…5 and height 0…4, four horizontal and
three vertical lengths and each extension. Fold out-of-range
coordinates by repeated reflection in the oracle. The dyadic
coefficients and small integers give exact comparisons even
across the different summation orders. Test nonfinite kernels
and overflow in both passes separately.

On Intel [GIL](references.md#c119--separable-convolution)
matched all 145,152 outputs for the two common edge policies.
All timing checksums matched over 15 paired groups, and earlier
C118 groups repeated. Kiln had lower medians at widths 1, 4097
and 65,539. GIL had lower medians at 31 and 257. At 65,539
with forward rows and zero extension the difference is close
to one GIL MAD. Reflection took 6.72 × 10⁶ ns (MAD 2.06 × 10⁴)
at that width. The largest timed case has 1,114,163 pixels
and 17,826,608 bytes of buffer payload. No matching reflection
comparison was identified.

| Extension | Width | Kiln | Boost.GIL |
|---|---:|---:|---:|
| Zero | 1 | 132 (0.28) | 242 (1.5) |
| Clamp | 1 | 163 (1.2) | 222 (2.9) |
| Zero, reversed | 1 | 132 (0.23) | 238 (0.29) |
| Zero | 257 | 2.18e+04 (28) | 1.6e+04 (61) |
| Clamp | 257 | 2.38e+04 (1.1e+02) | 1.58e+04 (2.1) |
| Zero, reversed | 257 | 2.18e+04 (15) | 1.6e+04 (57) |
| Zero | 4097 | 3.68e+05 (2.5e+03) | 5.73e+05 (2.6e+03) |
| Clamp | 4097 | 3.9e+05 (1.7e+03) | 5.75e+05 (2.5e+03) |
| Zero, reversed | 4097 | 3.62e+05 (7.5e+02) | 5.83e+05 (9.2e+03) |
| Zero | 65539 | 5.9e+06 (4.5e+03) | 5.95e+06 (4.6e+04) |
| Clamp | 65539 | 6.41e+06 (1.5e+04) | 6.71e+06 (7.7e+04) |
| Zero, reversed | 65539 | 5.85e+06 (3.1e+04) | 6.77e+06 (1.2e+05) |

## C120 · Pixel-center bilinear resize

`bilinear_resize(image,width,height)` returns a new packed UInt8
image without retaining the source. Map destination column i to
source coordinate (i+½)·source_width/width−½. Apply the same
mapping vertically. Clamp both coordinates to the nearest source
center on that axis when outside. A singleton source axis is
constant. A singleton destination axis samples the source midpoint.
Interpolate before rounding, then round once to the nearest byte,
taking exact halves toward the larger value.

Reject negative dimensions and unrepresentable output sizes.
An empty destination returns an empty list even on an empty
source. A nonempty destination requires a nonempty source.
This is point sampling without a low-pass filter. Downsampling
can alias high-frequency detail.

### Exact rounding

Use the bilinear interpolation law from [C37](interpolation.md#c37--bilinear-grid).
The owned Float64 grid requires at least two knots per axis.
Here the input is borrowed, singleton axes are valid, and
byte ties need exact comparisons. Write a source coordinate as
((2i+1)S−D)/(2D), where S and D are positive source and target
extents. Clamp at the endpoints. Else use the quotient and its
successor as indices and the remainder as the right weight in
units of 1/(2D). These complementary weights sum to one per axis.
Compute both horizontal numerators, combine them vertically,
add half the final denominator and divide once. The result is
in [0,255] because the four weights are nonnegative and sum to
one. There is no intermediate channel rounding.

For signed 64-bit dimensions (2i+1)S<2¹²⁷. The final denominator
is four times the checked output area and is below 2⁶⁵. Even
after multiplying by 255 and adding the rounding bias the total
fits signed 128-bit arithmetic. Use constant extra space and
O(1+N) work for N output bytes. At most four samples per pixel
are read, including at the clamped edges.

Compare 1,120 size combinations against direct tent weights
over every source pixel in reversed, guarded layouts. Independently
check affine ramps against C37 on dyadic coordinates, exact
midpoints, corner extension, a two-dimensional case where early
rounding changes the answer, empty outputs and overflow.

On Intel [GIL](references.md#c120--bilinear-resize) matched
all 178,560 bytes on dyadic grids. The timing checksums matched
in all 15 groups and earlier C119 groups repeated. GIL had
lower medians throughout. Kiln uses exact integer arithmetic
for all target widths. The largest destination has 262,144
output bytes. GIL's floating intermediate uses an additional
2,097,152 bytes for this comparison. The reversed layout
preserves the source dimensions.

| Layout | Width | Kiln | Boost.GIL |
|---|---:|---:|---:|
| Up | 1 | 439 (3.7) | 82.8 (0.1) |
| Down | 1 | 526 (2.9) | 95.3 (0.16) |
| Reversed | 1 | 197 (1.2) | 82.8 (0.02) |
| Up | 64 | 1.06e+04 (2.7e+02) | 4.4e+03 (4.1) |
| Down | 64 | 1.03e+04 (1.3e+02) | 4.31e+03 (3.9) |
| Reversed | 64 | 1.02e+04 (14) | 4.39e+03 (2.5) |
| Up | 16384 | 2.62e+06 (6.4e+03) | 1.09e+06 (2.3e+03) |
| Down | 16384 | 2.62e+06 (6.1e+03) | 1.12e+06 (3.5e+03) |
| Reversed | 16384 | 2.64e+06 (1.9e+03) | 1.09e+06 (1.9e+03) |
