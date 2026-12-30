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
