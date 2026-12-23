# Image analysis

[Source](../src/datastructures/image_analysis.mojo) ·
[example](../examples/image_analysis.mojo) ·
[tests](../tests/test_image_analysis.mojo) ·
[driver](../benchmarks/image_analysis.mojo)

Run `pixi run test-image-analysis` and `pixi run example-image-analysis`.
All image inputs are borrowed [grayscale windows](raster.md) with
signed row strides. Returned images are owned, row-major and
unmodified by later input writes. Empty axes yield no pixels.

## C121 · Histogram equalization

`equalize_histogram(image)` maps each sample v to
⌊255·count(pixel≤v)/N⌋ for N pixels. Use the full empirical
cumulative distribution including the first occupied value.
A constant image becomes all 255, including a constant black
image. Ignore padding, retain neither the source nor a borrow,
and return a new packed byte list with the same logical shape.

C117 guarantees disjoint rows within a single addressable span,
so N=width·height≤Int.max. The table counts each logical sample
exactly once. Its prefix through v therefore counts all values
at most v, is nondecreasing and never exceeds N. Compute 255
times that number in UInt128 before integer division. Map each
pixel through the resulting byte table. Empty axes bypass the
histogram, even for an unused extent of Int.max.

The two passes and 256 bins take O(N+256) time and constant
scratch (2,048 count bytes and 256 mapping bytes on 64-bit
hosts), plus N bytes of output. There is no per-row allocation.
The independent tests count values ≤v directly on all 330
histograms of at most seven samples from {0,127,128,255}.
Check monotonicity on all pairs, every byte as a constant and
a complete descending ramp. Reverse and pad 63 more layouts.
Use the pinned List and Span APIs for comparison and clear the
backing list before inspecting snapshots.

### Intel measurements

Tables in this chapter show median ns per call (MAD) on Intel
CPU 3, seven batches after two warmups under the [Horizon
protocol](horizon.md#verification-method). Check complete
outputs before timing. Vary the window between calls, include
output allocation and destruction, and consume results. Memory
figures count buffer payload without allocator overhead. AMD
verification after the reimage is pending.

[Boost.GIL](references.md#c121--histogram-equalization) and
Kiln agreed on 22,860 bytes for the power-of-two areas and on
all 15 workload checksums. The native median was lower in each
group. At the largest width the packed output is 262,144 bytes.
Constant pixels made the native pass slower than the ramp there.
The smallest fixtures showed variability, including a lower
median at width 16 than at width 1. Avoid extrapolating these
measurements to arbitrary image sizes.

| Input | Width | Kiln | Boost.GIL |
|---|---:|---:|---:|
| Ramp | 1 | 1.58e+03 (1.7) | 1.33e+04 (2.4e+02) |
| Constant | 1 | 1.36e+03 (2.2e+02) | 1.25e+04 (59) |
| Four levels, reversed | 1 | 884 (51) | 1.26e+04 (57) |
| Ramp | 128 | 1.46e+03 (8) | 6.18e+04 (1.1e+02) |
| Constant | 128 | 3.6e+03 (3.6) | 5.04e+04 (2.6e+02) |
| Four levels, reversed | 128 | 1.81e+03 (14) | 6.22e+04 (1.4e+02) |
| Ramp | 16384 | 1.05e+05 (88) | 4.26e+06 (2.3e+04) |
| Constant | 16384 | 3.92e+05 (8.4e+03) | 2.79e+06 (3.5e+04) |
| Four levels, reversed | 16384 | 1.51e+05 (1.8e+03) | 4.45e+06 (6.3e+03) |
