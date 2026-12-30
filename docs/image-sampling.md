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
Compute the ratios as exact rationals from the
binary64 inputs and round each once to nearest
with ties to even. This avoids intermediate
overflow and spurious singularity. Final coefficients
can round to zero. A rounded inverse need not
recover the original coordinates exactly.

All operations are read-only and return independent
values. Work and storage are O(1) with fixed binary64
input and the stated width cap. Exact inversion can
allocate temporary integers of a few thousand bits.
Mapping, construction and composition use no heap
storage. Run `pixi run test-image-affine` for the
[tests](../tests/test_image_affine.mojo) and
`pixi run example-image-affine` to
[compose and invert](../examples/image_affine.mojo).
