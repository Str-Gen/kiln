# Image derivatives

[Implementation](../src/datastructures/image_derivatives.mojo) · [Grayscale views](raster.md) · [Boost.GIL checks](references.md#boostgil-image-derivatives)

## E345 · Sobel gradients

`SobelGradient[lanes=8](image, edge=EdgeMode.zero)`
reads a `GrayView` of unsigned bytes. No input is
changed or retained. The result owns two signed
16-bit planes in row-major order. Copies own their
storage. `width()` and `height()` return the source
dimensions, including any zero axis. The read-only
spans from `dx()` and `dy()` live as long as their
owner stays in place. Index either at y×width+x.
All four queries take O(1) time and storage.

Increasing x points right and increasing y down.
For each horizontal difference subtract the left
sample from the right one and add those differences
across the rows above, at and below the pixel with
weights 1, 2 and 1. Exchange the axes for the
vertical difference. This unnormalized convention
gives (8a,8b) inside an affine patch ax+by+c.
The signed result is bounded by 4×255 = 1020.
Compute both differences from the same eight
neighbors by sharing the two diagonal differences.

`EdgeMode.zero` supplies zeros outside the image.
`clamp` repeats the nearest boundary sample.
`reflect` mirrors around the endpoint, so −1 maps
to 1 unless the axis is a singleton. Negative row
stride changes storage order only. Use widths
1, 2, 4, 8 or 16. The first column, last column
and the partial group use scalar border logic.
Every complete SIMD load stays within one row.
The result is exact at every width.

For N pixels use O(1+N) work, two N-element lists
and O(lanes) temporary values. Empty input yields
empty planes. Reject an unrepresentable plane size
with `RasterError.output_too_large()` before allocation.

Run `pixi run test-sobel-gradient` for the
[direct and separable models](../tests/test_sobel_gradient.mojo)
and `pixi run example-sobel-gradient` for
[a vertical step](../examples/sobel_gradient.mojo).

## E346 · Second differences

`SobelHessian[lanes=8](gradient)` borrows a
`SobelGradient` during construction and owns
three signed 16-bit planes. Choose the SIMD width
independently from the gradient under the same rules.
`dxx()` and `dxy()` give the horizontal and
vertical derivatives of dx. `dyy()` gives the
vertical derivative of dy. Each pass extends its
own input according to the original border mode.
The mixed entry uses this order even when swapping
the operators would change boundary values.

The O(1) shape and span queries have the same
lifetimes and row order as the gradient. Empty
planes keep the input shape. The difference of
two first derivatives is bounded by 2040 and
the sum of four weighted differences by 8160.
Every intermediate diagonal and weighted sum
fits in a signed 16-bit lane. For any quadratic
patch at least two samples from its edges, the
three planes equal 64 times the corresponding
second derivatives. Each 3×3 operator multiplies
a linear slope by eight and cancels its constant
and centered quadratic terms.

Use O(1+N) work and storage, three packed lists
and O(lanes) extra workspace. The second pass
omits the unused horizontal calculation at compile
time. Run `pixi run test-sobel-hessian` for
[direct models](../tests/test_sobel_hessian.mojo)
and `pixi run example-sobel-hessian` for
[a quadratic example](../examples/sobel_hessian.mojo).
