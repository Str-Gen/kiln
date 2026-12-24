# Parametric paths

Use [Bézier](../examples/bezier_curve.mojo) when the controls define
the shape of one polynomial. Use [Catmull–Rom](../examples/catmull_rom.mojo)
when the path must pass through each supplied point. For a graph of a
single measured quantity over time, see [Hermite interpolation](shape-interpolation.md)
or [uniform samples](cardinal-interpolation.md).

| Operation | `BezierCurve[d]` | `CatmullRom[d]` |
|---|---|---|
| Controls | n ≥ 2 | n ≥ 4, including a distinct first and last point |
| Domain | [0,1] | [0, `max_parameter()`] |
| Construction and copying | O(nd) | O(nd) |
| One value or tangent | O(nd) | O(log n + d) |
| q queries of one kind | O(1+qnd) | O(1+q(log n+d)) |
| Owned storage | O(nd) | O(nd) |

## Shared interface

[Both paths](../src/datastructures/parametric.mojo) accept an immutable
span of `Array[Float64, d]` or a `CurvePoints` table. The dimension d
is positive and known at compile time. A table implements `__len__`,
declares `dimension` and returns a fresh fixed array from `point(i)`
for each valid index. Use this adapter to read points from separate
coordinate columns or generate a control polygon without an intermediate
list. Require stable input, O(1) length and O(d) point reads. The
constructor visits points once, in order, and retains no references to
the source. Later changes to the input do not affect the path.

- `len(path)` returns the supplied count in constant time.
- `value(t)` and `tangent(t)` return independent fixed arrays. A tangent
  is the derivative with respect to the path parameter. Its length
  includes the parameter speed. No normalization is applied.
- `values[width](times)` and `tangents[width](times)` preserve input order.
  They own a list of q arrays, empty for an empty span. The default width
  is the compilation target's Float64 width. Select 1, 2, 4 or 8. Each
  lane handles one parameter. Scalar-aligned, complete groups are loaded
  directly. For a short final group duplicate a valid parameter and
  publish only the requested results.
- Each query is read-only. Scratch is O(d) for one result and O(d × width)
  for a batch, excluding the O(qd) output. Endpoints are included.
  Invalid input never publishes a partial batch. All queries are checked
  in order before the first evaluation.

`InterpolationError.invalid_shape` covers too few controls.
`nonfinite_data` covers an infinite or NaN coordinate.
`nonfinite_argument` and `out_of_domain` reject invalid queries.
`arithmetic_failure` covers a nonrepresentable derivative or other
nonfinite result. These are floating-point algorithms. Cancellation
can make relative errors large close to zeros of the curve or tangent.

## Bézier evaluation

For degree m = n−1 the polynomial is the weighted sum of the controls
with Bernstein weights Bᵢ = C(m,i)tⁱ(1−t)ᵐ⁻ⁱ. The derivative uses
degree m−1 with controls m(Pᵢ₊₁−Pᵢ). Store the differences once, deferring
multiplication by m. If a coordinate subtraction overflows, halve both
operands for that coordinate and restore the factor of two after the
reduction. Use the original local differences at either endpoint.
The curve interpolates the first and last controls exactly, including
the sign of zero.

For up to four terms, repeated affine combinations implement de Casteljau
in registers. Larger polygons use a **linear pass**. Reverse the controls
when t > 1/2 and set u = min(t,1−t). The result is unchanged by Bernstein
symmetry. Start at the far end. For the suffix beginning at i let Q be
its normalized weighted average and f the fraction of the suffix mass in
its first term. Initially Q = Pₘ and f = 1. Extending one position to
the left gives

```text
a = f i (1−u)
b = (m−i+1) u
Q ← (a Pᵢ₋₁ + b Q) / (a+b)
f ← a / (a+b)
```

This follows from Bᵢ₋₁/Bᵢ = i(1−u)/((m−i+1)u). The update at u = 0
simply takes the preceding point. Each step computes the smaller share
directly and interpolates from the more heavily weighted endpoint.
Opposite signs can overflow a subtraction even when the average fits,
so a weighted sum handles that case. The completed suffix includes all
controls. Each of the m steps uses O(d) operations and carries one point
and one fraction per lane.

At very high degree an endpoint weight can underflow while its product
with a large coordinate remains representable. If the final share is
below 10⁻²⁸⁰ on more than 900 terms, recompute that lane by propagating
the ratios of successive Bernstein weights with separate binary exponents.
Use compensated sums for each numerator and the common denominator.
This adds at most one linear pass per affected coordinate. The
[tests](../tests/test_bezier_curve.mojo) include a basis value 2⁻¹²⁰⁰
times a coordinate 2¹⁰⁰⁰, control counts through 4,097, independent
Bernstein sums, affine transformations and reversal.

## Centripetal Catmull–Rom

For consecutive controls P and Q, add √‖Q−P‖₂ to the parameter. Compute
the Euclidean norm from scaled coordinate differences before taking its
square root. This avoids overflow from squaring large differences and
underflow from squaring small ones. Reject coincident cyclic neighbors
and any step that fails to increase the finite axis with `invalid_axis`.

The open path stops at the last control. With `closed=True` include the
edge back to the first, repeating its value and tangent exactly.
Both forms use the last point as the outer neighbor before the first
and the first after the last. `parameter(i)` returns the knot of a
supplied point in O(1) and raises `out_of_domain` for i outside [0,n).
`max_parameter()` returns the final parameter in O(1), including the
extra closing interval when requested.

For incoming and outgoing spacings h and k and secants L and R, the
tangent is (kL + hR)/(h+k). Differentiating the two linear blends on
the longer interval gives these opposite weights. Each segment is the
unique cubic matching its two endpoints and these two tangents. The
constructor computes them once per coordinate. Evaluation shares
[bracket lookup](../src/datastructures/_knot_lookup.mojo) with the
higher Hermite splines. Each SIMD lane maintains its own inclusive
bracket and halves the interval until it spans one cell. The same
bracket serves all coordinates. Evaluate from the nearer endpoint to
retain small distances and use the exact stored data at knots.

[Tests](../tests/test_catmull_rom.mojo) propagate both values and
derivatives through independent interpolation pyramids. Translation,
reflection of one coordinate, uniform scaling and reversal
have explicit fixtures across the two paths. See the [comparison
protocol](references.md#parametric-and-cardinal-panels) and the
[unit-square discrepancy](e-series/review-wave14.md#catmullrom-tangents)
for the scope of the Boost tangent comparison.
