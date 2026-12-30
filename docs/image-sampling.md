# Affine image sampling

[Implementation](../src/datastructures/image_sampling.mojo) · [Grayscale views](raster.md) · [Boost checks](references.md#boostgil-affine-image-sampling)

## E353 · Image coordinates

`ImageAffine(a=1,b=0,c=0,d=1,e=0,f=0)` owns six
finite binary64 coefficients. The default is the
identity. Pixel centers have integer coordinates
with x increasing right and y increasing down.
`map(x,y)` returns the pair

    (a x + c y + e, b x + d y + f).

Evaluate the y term and translation with a fused
multiply-add, then add the x term with another
fused operation. `map_lanes[w](xs,ys)` computes
the same expressions in groups of 1, 2, 4, 8 or
16 lanes. A nonfinite input or result rejects
the whole call with `RasterError.arithmetic_failure()`.
This also applies to constructors, composition
and inversion.

`translation(x,y)`, `scale(x,y)` and
`rotation(radians)` are static constructors.
Positive angles rotate clockwise about the origin
in image coordinates. Scale factors may be zero
or negative. All maps admit singular coefficients.

`m.then(n)` applies m first. In block form if
m(p) = Ap + u and n(p) = Bp + v the composition
is BA p + Bu + v. Form each linear coefficient
as a rounded product of the second terms followed
by one fused multiply-add of the first terms.
Apply n to u for the translation. Rounding the
coefficients can differ from mapping twice.

`inverse()` rejects singular maps. For nonzero
D = ad−bc its six coefficients are

    (d, −b, −c, a, cf−de, be−af) / D.

Multiplying its linear part by the original gives
the identity. Its translation cancels the original
offset after applying that inverse linear part.
Treat the binary64 inputs as exact rationals.
Round each ratio once to nearest with ties to even.
This avoids intermediate
overflow and spurious singularity. Final coefficients
can round to zero. A rounded inverse need not
recover the original coordinates exactly.

When all nonzero input magnitudes lie between
10^−100 and 10^100, products are below 2^666
on a grid no finer than 2^−770. A fused residual
can therefore detect any rounding of a product.
Use a magnitude-ordered compensated sum to check
each subtraction. Only if the determinant and
both translation numerators are exact through
all those steps can ordinary binary64 divisions
give the requested coefficients directly.
Otherwise use [BigRational](big-rational.md)
throughout, including when a rounded determinant
vanishes. This keeps the singularity test exact.

All operations are read-only and return independent
values. Work and storage are O(1) with fixed binary64
input and the stated width cap. Exact inversion can
allocate temporary integers of a few thousand bits.
Mapping, construction and composition use no heap
storage. Run `pixi run test-image-affine` for the
[tests](../tests/test_image_affine.mojo) and
`pixi run example-image-affine` to
[compose and invert](../examples/image_affine.mojo).

## E354 · Nearest neighbor

A `GraySampler` policy supplies an implicitly
copyable `Value`, a static `sample(image,x,y)`
returning `Optional[Value]`, and a static
`byte(value)` for a present sample. These operations
take O(1) time and storage. Read the logical
`GrayView` only during the call. Return a copy.
Changes to the backing bytes affect future reads.
Empty images, nonfinite coordinates and points
outside the policy footprint return `None`.

`NearestGray.sample(image,x,y)` returns a byte
at the nearest center, breaking ties away from
zero. Its byte conversion is the identity. For
an axis of length n the support is (−½,n−½).
Check the lower limit and machine integer range
before conversion. Truncation toward zero maps
the small negative fringe to index zero. For
nonnegative x compare the fractional part with
½ and increment the index on a tie. The subtraction
is exact for a nonzero truncated integer by the
factor-of-two bound, and trivial for zero. This
distinguishes the predecessor of ½ from the tie
itself. Check the index against n before any load.

Run `pixi run test-nearest-gray` for the
[grid and boundary tests](../tests/test_nearest_gray.mojo)
and `pixi run example-nearest-gray` for
[a half-pixel tie](../examples/nearest_gray.mojo).

## E355 · Bilinear intensity

`BilinearGray.sample(image,x,y)` returns a binary64
gray level in [0,255] under the E354 ownership and
cost rules. Each nonempty axis accepts [−1,n).
Clamp the two edge fringes to their nearest endpoint.
In between, split the coordinate into a lower index
and a fraction. The upper index is one greater.
The first or last center is also the only neighbor
on a clamped fringe or singleton axis. Validate
both axes before reading a pixel.

For fraction u and intensities a,b use the rounded
difference b−a and the fused expression a+u(b−a).
Blend both rows horizontally, then vertically and
clamp the result. In real arithmetic this gives
the four-corner weights (1−u)(1−v), u(1−v),
(1−u)v and uv. They are nonnegative and sum to
one. General floating coordinates can incur
rounding at each operation. The separate `byte`
operation clamps to [0,255] and rounds to nearest
with ties upward, mapping NaN to zero. C120 uses
an exact rational center grid with its own rounding
guarantee for arbitrary destination dimensions.

Run `pixi run test-bilinear-gray` for the
[integer tent and resize comparisons](../tests/test_bilinear_gray.mojo)
and `pixi run example-bilinear-gray` for
[a fractional intensity](../examples/bilinear_gray.mojo).

## E356 · Mapped output

`resample_gray[S=BilinearGray, lanes=8](image, dst_to_src, width, height, background=0)`
creates a packed row-major `List[UInt8]`. For each
integer destination pixel center (x,y) evaluate
`dst_to_src.map(x,y)` and sample there with S.
Pass the inverse of a source-to-destination map
when starting from that direction. There is no
implicit half-pixel translation. A singular
destination-to-source map can repeat a row, column
or single value. Missing samples yield the given
background. Empty sources fill the entire output
with background without evaluating coordinates.

Require nonnegative output dimensions, a byte
count fitting Int, and each nonempty output extent
at most 2^53. The last condition makes every
integer center exactly representable. Report
`RasterError.invalid_shape()` or
`RasterError.output_too_large()` respectively.
An empty output needs no coordinate mapping.
A nonfinite mapped coordinate raises
`RasterError.arithmetic_failure()`. No partial
result escapes. Keep the source unchanged and
independent of the returned bytes.

Supply any `GraySampler` with the stated constant
cost and read-only contract. Select 1, 2, 4, 8
or 16 lanes. Form groups of consecutive x values
and a repeated y, then apply both nested fused
operations to each coordinate. Evaluate samples
in lane order and use a scalar tail. Every output
center belongs to exactly one group or tail.
Work and result storage are O(1+width×height).
Auxiliary space is O(lanes).

Run `pixi run test-resample-gray` for the
[direct sampler comparisons and custom policy](../tests/test_resample_gray.mojo)
and `pixi run example-resample-gray` for
[a clockwise turn](../examples/resample_gray.mojo).

### Sampling specializations

Width one follows the direct sampler. Wider built-in
groups first check whether every lane lies inside
a complete two-by-two neighborhood. Only then
convert the nonnegative coordinates to indices,
gather the source bytes and store the whole group.
The nearest index is either the lower neighbor
or the next one. Bilinear groups use the same
two horizontal fused interpolations, vertical
interpolation and rounding as the scalar policy.
The signed row pitch is applied after coordinate
checks. Clip-sensitive groups and all custom
policies retain the scalar sample calls.

Exact integer translations on the built-in wider
paths can copy row spans. Require each extent
and offset magnitude at most 2^52. Every sum of
an integer center and translation is then exactly
representable. Intersect the destination with
the source rectangle translated back, extending
the first row and column by one position for
bilinear sampling. If present, copy the extra
first pixel separately. The rest of each overlap
is a single contiguous range, even with negative
row pitch. All remaining bytes keep the background.
