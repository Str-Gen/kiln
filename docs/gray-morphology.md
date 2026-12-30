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
window area. The following operations share these
contracts, including empty inputs and invalid windows.

[Bright pixel](../examples/gray_opening.mojo) · [Tests](../tests/test_gray_opening.mojo)
