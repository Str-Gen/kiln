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

## E347 · Hessian response

`hessian_response[lanes=4](image, radius=0)` reads
a `SobelHessian` and returns a fresh packed
`List[Float64]` with the same row order. For each
pixel where a centered (2r+1)×(2r+1) window fits,
let A, B and C be the sums of dxx, dxy and dyy
respectively and S the pixel count in the window.
Return (AC−B²)/S², the determinant of the mean
matrix. The sign distinguishes same-sign from
opposite-sign curvature. At radius zero this
uses the unsmoothed matrix. A window may include
matrix entries computed from extended image edges.
The response itself uses complete windows only.

An incomplete window gets zero. Empty input yields
an empty list. Test for a fit before forming the
diameter so an oversized radius is safe. Reject
negative radii with `RasterError.invalid_kernel()`.
Reject any unrepresentable result or workspace
size or a fitting area above ⌊2^53/8160⌋ with
`RasterError.output_too_large()`. These limits
make each signed 64-bit entry sum exactly convertible
to binary64. Products and division use binary64
rounding, including in the scalar path.

Keep three sums per column. Insert the first
2r+1 rows, then remove the departing row before
inserting the next. Each column now covers precisely
the required vertical range. Starting from the first
2r+1 columns, slide the box one column at a time,
adding the entering column and removing the departing
one. The difference of any two column sums fits
within twice the sum bound. Row updates use full
groups of 1, 2, 4, 8 or 16 columns and scalar tails.
Each row enters once and leaves at most once.
The initial horizontal sum costs at most one row
per output row. Total work is O(1+N), including
result initialization. Extra storage is O(1+width).

Run `pixi run test-hessian-response` for the
[direct box oracle](../tests/test_hessian_response.mojo)
and `pixi run example-hessian-response` for
[a saddle](../examples/hessian_response.mojo).

## E348 · Harris corners

`harris_response[lanes=4](image, radius=1, k=0.04)`
reads a `SobelGradient` and returns a new row-major
`List[Float64]`. Use the same centered windows,
shape, radius, width and storage rules as E347.
Choose finite k in [0,¼]. Invalid k or a negative
radius raises `RasterError.invalid_kernel()`, even
on empty input. There is no nonmaximum suppression
or corner threshold.

Sum dx², dx·dy and dy² across the box as A, B and C.
Use (AC−B²−k(A+C)²)/S², the determinant of the
mean structure tensor minus k times its squared
trace. The implementation evaluates the penalty
as (k × trace) × trace. In exact arithmetic a flat
window scores zero, a nonzero rank-one tensor scores
negative for positive k, and two equal positive
eigenvalues score positive for k below ¼. Decisions
near zero can be sensitive to binary64 rounding.

The shared column filter asks its input for three
entries per pixel. The gradient implementation forms
them on demand by widening each first derivative
to a signed 32-bit lane before multiplication.
Each absolute product is at most 1,040,400. The
fitting area limit is ⌊2^53/1040400⌋ to make each
entry sum exact in binary64. The signed integer
trace fits in 64 bits and converts once. The
Hessian implementation loads the three planes
directly and omits the trace calculation at compile
time. Both methods have the same linear work bound
and one-row auxiliary storage even at large radii.

Run `pixi run test-harris-response` for the
[direct tensor oracle](../tests/test_harris_response.mojo)
and `pixi run example-harris-response` for
[a corner and an edge](../examples/harris_response.mojo).

### Specializations and initialization

The two Sobel passes initialize each allocated
plane once by writing every complete row. No
prefill is needed. The Sobel loops own each
requested output and cannot raise during a pass.
At radius zero, process whole packed planes in
SIMD groups without a column buffer or any neighbor
reads. A group can cross a row boundary in this
case. At radius one use three adjacent loads of
the vertical sums per entry. Every complete output
group of w pixels needs w+2 available columns.

For wider windows, compute the first value of
each row and group subsequent transitions into
SIMD vectors of entering minus leaving columns.
Inclusive prefix sums of these differences plus
the preceding whole-window sum recover all new
windows. Each doubling stage combines consecutive
differences, which telescope to the difference
of two complete window sums. Thus even intermediate
sums stay within twice the entry-sum bound.
The final lane advances the scalar carry, followed
by scalar tail transitions. The fixed width cap
keeps work linear in the number of pixels.
See the [measurements](e-series/review-wave87.md)
for the cost of the different paths.
