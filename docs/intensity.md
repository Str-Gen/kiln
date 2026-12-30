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
