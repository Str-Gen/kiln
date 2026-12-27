# F081–F084 · Color images

[Contracts](../color.md) · [GIL procedure](../references.md#boostgil-color-images) · [Driver](../../benchmarks/color_images.mojo)

## Memory and arithmetic

Kiln's grayscale descriptor already checks signed strides, offsets,
empty rectangles and cropped spans. Reuse it for the active bytes
of a color row. A mutable pixel write narrows its local pointer only
under the mutable-origin constraint, following `Span.fill` in the
pinned stdlib. Two compile probes rejected pixel and row mutation
through immutable backing. Two more rejected zero and excessive
vector widths.

Packed triples use the [three-byte field routes](../endian.md#consecutive-integer-fields).
Four-channel blocks use native word loads with byte-order correction.
A group is loaded only when all its pixels fit. Widening to unsigned
32-bit lanes covers the largest luminance numerator 4,186,112.
For channel product t up to 65,025, the rounded value is
`(u + (u >> 8)) >> 8` with u = t + 128. Native tests compare every
channel and alpha pair with rounded division by 255, check all 16
order changes and cover padding, reversal, windows, independently
strided planes, invalid shapes, zero axes and incomplete groups.

Against GIL all 1,419 output buffers matched byte for byte over
widths 1 through 129. This covers the crop, three planes and seven
other conversions from RGB, BGRA or gray. The integer weights and
rounding apply to these eight-bit formats.

## AMD timing

Use Mojo 1.3.0 (`421b1046`) with default release settings and g++
13.3 C++20 with `-O3 -march=x86-64-v3 -ffp-contract=off -DNDEBUG`.
Pin a logical CPU on the Threadripper PRO 9955WX. For four rows
of n = 19, 257 and 2,053 pixels, use max(2,16384//n) images per
sample, two warmups and seven samples in each of three processes.
Time allocation, transformation and consumption. The seven modes
and three sizes gave 2,646 checksums across the five final widths
and GIL, 4,851 including the initial scalar implementation. All
agreed. Here are medians ± MAD in ns for one 2,053 × 4 image.

| Operation | Width 1 | Width 8 | Width 16 | GIL |
|---|---:|---:|---:|---:|
| RGB to gray | 24729 ± 23 | 863 ± 1 | 610 ± 6 | 1936 ± 3 |
| Gray to RGB | 5687 ± 6 | 715 ± 9 | 575 ± 16 | 557 ± 1 |
| RGB to planes | 22405 ± 11 | 874 ± 9 | 700 ± 6 | 740 ± 1 |
| Planes to RGB | 5739 ± 17 | 727 ± 6 | 607 ± 11 | 780 ± 1 |
| RGB to RGBA | 26200 ± 23 | 1249 ± 23 | 1000 ± 10 | 3395 ± 3 |
| BGRA to RGB | 33480 ± 104 | 1850 ± 20 | 1323 ± 19 | 1814 ± 1 |
| BGRA to gray | 27224 ± 56 | 1671 ± 1 | 913 ± 4 | 2810 ± 3 |

Width 16 improved all seven large-image medians over width one.
On 19 columns, splitting at width two took 77 ± 1 ns versus 94 ± 1
at width 16. GIL was faster on those short rows. Keep the explicit
width choice. The default uses the target's 32-bit lane count capped
at 16. The benchmark has 110,628 bytes of text.

## Integration checks

Ten focused source programs including the raster checks ran in
4.7 seconds with four workers. All ten package clients ran in
8.6 seconds with five workers. The package measured 4,926,538 bytes.
Formatting left 1,301 files unchanged. The lock stayed unchanged.
On AMD, 380 test runners and 378 examples passed, with 1,867 cases
in 377 summaries and three assertion programs. Generic x86-64 ran
all 17 focused cases. The ten clients and benchmark compiled for
generic Linux AArch64. Intel and ARM execution are pending.
