# Byte intensity maps

[Implementation](../src/datastructures/intensity.mojo) · [Boost.GIL comparison](references.md#boostgil-intensity-maps)

## E281 · Match two gray images

Use `histogram_match_map(source, reference)` to retain a reusable
`IntensityMap`. Apply it to another [GrayView](raster.md) with
`levels.apply[8](image)`, or index it with any UInt8. For one
image use `match_histogram[8](source, reference)`. Omit the
width for the scalar path. An empty source gives identity and
an empty result. Any nonempty source requires a nonempty
reference or raises `ImageError.invalid_histogram()`. Their
sizes, strides and offsets can differ. The two views may alias.

At input level i let A be the count of source pixels at or below
i. With N source and M reference pixels, map i to the occupied
reference level whose relative cumulative count is nearest to
A/N. Break ties toward the lower intensity. This defines all
256 entries including unused source levels. A constant source
therefore maps to the highest occupied reference level. A
constant reference maps every input to its sole level.

For successive occupied reference levels let their cumulative
counts be B and C. The next level is strictly closer exactly
when 2AM > (B+C)N. These midpoints strictly increase and A
never decreases. Advancing at this test therefore locates the
minimum without revisiting earlier bins. Raster rows are
disjoint so each total fits in Int. Compute both sides after
widening to unsigned 128 bits, enough for twice the product of
two signed 64-bit maxima. No rounding is needed.

Building or matching takes O(N+M+256) work and O(256) scratch
beyond owned output. `IntensityMap()` initializes identity in
O(256) time. A map owns 256 UInt32 entries and no pixel storage.
A lookup costs O(1). Applying a map to P pixels costs O(1+P)
work with O(1) scratch at fixed positive power-of-two width and
returns P new packed bytes in logical row order. Complete groups
gather with zero-extended byte indices. Row tails stay scalar.
Inputs are never modified. The output and table remain valid
after resizing the original buffers.

The pinned standard library supplies Array, Span and SIMD
gathers. It has no matching operation. Run
`pixi run test-histogram-match` and
`pixi run example-histogram-match`. The [tests](../tests/test_histogram_match.mojo)
enumerate 6,889 distribution pairs and independently minimize
cross-multiplied distances. They also cover self-matching, empty
axes, padding, reverse rows, all byte keys and widths 1 to 16.

## E282 · Match color channels

`match_color_histogram[8](source, reference)` accepts any pair of
[ColorView](color.md) layouts. Compute three independent E281 maps
in canonical red, green and blue order. Use straight byte values,
including RGB from fully transparent pixels. Disregard reference
alpha and copy source alpha exactly if present. Return a new
packed byte list in **source** order, with no padding. Neither view
is modified. Views may alias. An empty source returns no bytes.
An empty reference with nonempty source raises
`ImageError.invalid_histogram()`.

Both input passes increment three counters per pixel. The final
pass uses the existing color deinterleave and packing operations
for full groups. Scalar processing handles tails. With width 1
(default), 2, 4, 8 or 16 the bounds are O(N+M+256) work and
O(256) extra space beyond the output of three or four bytes per
source pixel. No temporary channel planes are needed.

Run `pixi run test-color-histogram-match` and
`pixi run example-color-histogram-match`. The
[tests](../tests/test_color_histogram_match.mojo) compare against
scalar split planes and gray matching on all 16 order pairs.
They vary row direction, offset and tails, check guards and
ownership, match an image to itself and verify alpha independence.

## E283 · Equalize with a count limit

Call `clipped_histogram(counts, factor)` for a new array of 256
Int counts. Supply exactly 256 nonnegative counts with sum N
representable by Int and a factor from 1 through 256. Invalid
inputs raise `ImageError.invalid_histogram()`. The input is
unchanged. Zero mass returns all zeros. The cap C is
ceil(N × factor / 256). Split N into quotient and remainder
before multiplying. Both terms fit and their sum is at most N.

Clip every count to C. With E excess units and F bins still
below C, distribute floor(E/F) units to each such bin, stopping
at C. Repeat until E < F or E = 0. This batches complete rounds.
Each batch either saturates a bin or leaves less than a round.
Every subtraction from E adds the same amount to a bin. Since
256C ≥ N, E > 0 implies F > 0.

For a partial round, number free bins by ascending intensity
starting at zero. Add one unit at each rank
floor((2k+1)F/(2E)) for 0 ≤ k < E. These ranks are distinct
because F/E > 1. The implementation uses a running integer
error, adding 2E per free bin and subtracting 2F at a selection.
It crosses F strictly, placing exact boundary ties on the right.
The final histogram therefore preserves mass and respects C.
Worst-case work is O(B²) with B = 256 and O(1) scratch beyond
the returned array.

On a [gray image](raster.md), `clipped_histogram_map(image, factor)`
builds a reusable table. For each intensity use the floor of
255 times its redistributed cumulative count divided by N.
An empty image gives identity. Use
`equalize_clipped[width](image, factor)` for new packed output,
empty on either empty axis. The factor check applies to all
images. Width follows E281. Both operations borrow the image
unchanged and take O(N+B²) worst-case work and O(B) extra space.
With factor 256 the cap is N, giving exactly the
[ordinary equalizer](image-analysis.md).

Run `pixi run test-clipped-histogram` and
`pixi run example-clipped-histogram`. The
[tests](../tests/test_clipped_histogram.mojo) simulate single
rounds, calculate partial ranks directly, check all 256 factors,
and exercise total mass Int.max, invalid counts, signed strides
and every width against explicit cumulative tables.

## E284 · Blend neighboring maps

`equalize_adaptive[width](image, tile_width, tile_height, factor)`
accepts a borrowed [GrayView](raster.md). Require both tile
dimensions positive (`ImageError.invalid_window()`), then check
the E283 factor, even on empty views. Use width 1 (default), 2,
4, 8 or 16. Return a new packed list in logical order. An empty
axis gives an empty result. The source remains unchanged.

Partition from the upper left and use each tile's actual extent
at the right and bottom edges. Build one E283 table per tile.
Evaluate the surrounding tables at the original pixel value
and blend bilinearly between their centers. Clamp to the nearest
center outside the grid. For a single tile use E283 directly.
Also use that global rule for a constant image to avoid shading
from differences in the sizes of edge tiles.

Double each coordinate so the center of the half-open interval
[a,b) is a+b−1. For a pair of centers separated by D, the weight
of the second at twice-coordinate p is (p−left)/D and the first
gets its complement. At the outer edge take a single table with
denominator one. Interpolate vertically and then horizontally,
keeping numerators unrounded. Divide once by the product of the
two gaps and round down. The sum of the four nonnegative weights
is one, so even intermediate numerators are bounded by 255 times
the product. Use UInt32 SIMD only if that bound fits, with scalar
tails. Otherwise use scalar unsigned 128-bit arithmetic. Each gap
is at most twice its axis length, so the complete product times
255 is at most 1020 times the pixel count and fits.

Process each interval through its right center inclusive. The
next begins at the next pixel. The first and last intervals clamp
to the outermost map. This covers all pixels exactly once. After
finishing a horizontal strip the older tile row can never be
needed again. Swap the two lists and reuse their allocations.
For N pixels in K tiles across C columns, the worst case costs
O(N+KB²) work and O(CB) extra space with B = 256. Reject an
unrepresentable map row with `ImageError.output_too_large()`.

Run `pixi run test-adaptive-equalization` and
`pixi run example-adaptive-equalization`. The
[tests](../tests/test_adaptive_equalization.mojo) materialize
every map and find neighboring centers independently by search.
They cover all widths, one-pixel and partial tiles, constant
images, reverse rows, Int.max tile dimensions and a 4,106×4,106
image exceeding the UInt32 numerator bound.

## Exact scaling within a tile

The CDF and the final blend both require floor(wx/d). Use w = 255
on a cumulative count and w = 1 on an interpolation numerator.
For 1 ≤ d ≤ 2²⁴ form M = ceil(w × 2⁵⁶/d) once per map or segment.
The quotient rounded down is exactly (xM) shifted right 56 bits.

Indeed wx ≤ 255d. The upward error before flooring is less than
x/2⁵⁶ for positive x, at most 255d/2⁵⁶ < 1/d. A nonintegral
quotient is at least 1/d below the next integer and an integral
one cannot cross it either. Zero is exact. The product xM is at
most 255 × 2⁵⁶ + 255 × 2²⁴, which fits UInt64. Weighted sums in
this path fit UInt32 before widening. Larger denominators use
direct unsigned 128-bit division. Tests exercise CDF values on
both sides of every integer output for several image lengths.
