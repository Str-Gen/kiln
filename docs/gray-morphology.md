# Grayscale morphology

## E393 · Opening

`gray_opening(image,width,height)` takes the clipped
rectangular erosion E followed by the corresponding
dilation D. Each borrows a [GrayView](raster.md) of
N bytes with signed row stride. The result is a fresh
packed list in logical row order. Require positive
window dimensions even with an empty axis. Empty
gives empty. The [C123 window and index storage
errors](image-analysis.md#c123--rectangular-erosion-and-dilation)
apply, with no change to the original view or its aliases.

For one axis of window length k, E looks k div 2
positions back and the remainder ahead. D reverses
these extents. Therefore D uses the transpose of E's
neighborhood relation, even at clipped boundaries.
It agrees with `gray_dilation` for odd extents. For
even extents the reflected anchor is essential.
D(f) ≤ g exactly when f ≤ E(g). Indeed, each inequality
is equivalent to f(x) ≤ g(y) for every y in x's erosion
neighborhood. Thus D(E(g)) ≤ g. Both maps are monotone,
so D E D E = D E follows from D E ≤ identity and
E D ≥ identity. Opening is idempotent and removes
isolated bright features.

Each pass uses two separable monotone queues. A pixel
enters and leaves at most once per axis. The pair of
passes costs O(1+N) time and storage independent of
window area. In addition to its output, a pass
needs one temporary image and max(width of image,
height of image) indices. The second pass borrows
the first result. Its input, temporary
image and output can all be live together. Queue
updates are scalar because a comparison determines
which element the next comparison will read.

[Bright pixel](../examples/gray_opening.mojo) · [Tests](../tests/test_gray_opening.mojo)

## Verification

At `751ddd4` the [Boost.GIL comparison](references.md#boostgil-grayscale-morphology)
matched all 116,978 output bytes across two panels
of odd square windows. The native tests also check even and
asymmetric rectangles, idempotence, the bound by
the input, empty axes, Int.max window width, and
preservation of reversed rows and padding.

A separate AMD check used upper level sets to avoid
implementing another erosion followed by dilation.
For every 4×4 binary image, encode its white pixels
in a 16-bit mask. At each of the 16 centers form
the mask of the clipped erosion footprint. Take the
union of all footprint masks contained in the input.
A pixel survives exactly when it belongs to at least
one such footprint. Compare the union to the output
using 0 and 255, row stride −6 and offset 20.

Repeat with packed grayscale images. For each
seed s from 0 to 255, pixel j in row order is
(13j² + s(71j+1)) mod 256. Apply the set check to
each threshold 1 through 255. The number of surviving
levels at a pixel gives the expected byte because
both minimum and maximum preserve thresholding.
Take each window extent independently from 1 through
7 and Int.max. All 67,371,008 output bytes agreed
across the 64 shapes. Generic x86-64 and AddressSanitizer
runs covered the opening and existing image-analysis
tests and examples. AArch64 Linux coverage is limited
to object compilation.

## Opening measurements on AMD

These initial measurements cover E393 only, using
the [AMD configuration from wave 59](e-series/review-wave59.md#reproduction)
and the [second GIL panel](references.md#boostgil-grayscale-morphology).
Use the offset inputs unchanged. Prebuild GIL's square kernel. Each
timed call creates, fills, consumes and releases a fresh result.
Keep the entire result and sum its first pixel, three times pixel
N div 2 and eleven times its last pixel. Use max(2,4096 div N)
calls per batch. For each of three process pairs, warm up twice
and measure seven batches. Run Kiln first in pairs one and three
and GIL first in pair two. Pin to CPU 3 on the idle host. The
corresponding checksums agreed across all 378 measurements.

Median ± median absolute deviation in ns per image.

| Image | Square side | Kiln | Boost.GIL |
|---|---:|---:|---:|
| 7×4 | 3 | 365 ± 1 | 578 ± 0.4 |
| 7×4 | 7 | 342 ± 0.8 | 2,446 ± 6 |
| 7×4 | 15 | 336 ± 0.6 | 9,118 ± 11 |
| 65×33 | 3 | 20,982 ± 145 | 43,661 ± 95 |
| 65×33 | 7 | 20,897 ± 155 | 257,094 ± 927 |
| 65×33 | 15 | 18,838 ± 65 | 1,212,251 ± 932 |
| 257×129 | 3 | 326,719 ± 6,515 | 678,219 ± 270 |
| 257×129 | 7 | 304,035 ± 1,182 | 4,081,960 ± 1,447 |
| 257×129 | 15 | 288,356 ± 761 | 20,130,508 ± 2,193 |

Kiln specializes in rectangles. GIL's general kernel loop examines
every mask entry, even for an all-ones square. On the largest input,
increasing the window area by 25× raised GIL's median by about 30×.
The queue implementation's median changed by about 12%. The smaller
images had occasional outliers, including 135 µs for the Kiln 65×33
case at side three. No Intel timing is inferred from this panel.

For a separate 257×129 constant image of value 17 and a 15×15
window, breakpoints on the Mojo runtime aligned allocator recorded
two 2,056-byte index buffers and four 33,153-byte images after
input setup. The C++ adapter made three 33,153-byte calls to
`operator new` with its input and kernel already prepared.
These are allocation totals over the call. They include storage
that can be released before later allocations.

| Driver | Build s | Compiler peak KiB | Text bytes | Max process KiB |
|---|---:|---:|---:|---:|
| Kiln | 1.42 | 369,396 | 41,661 | 11,776 |
| Boost.GIL | 0.70 | 229,968 | 19,018 | 12,032 |
