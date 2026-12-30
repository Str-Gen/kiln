# Exact affine units

## E377 · Points and differences

Given a [custom dimension](custom-dimensions.md) D,
`AffineUnit[D,n,d,o,p]` maps a local reading x to
the coherent coordinate x·n/d + o/p. The positive
scale defaults to 1/1 and the signed origin to 0/1.
Each ratio uses `StaticRatio` reduction. Denominators
must be nonzero and the reduced terms must fit Int,
with positive denominators. These and the dimension
constraints are compile-time checks. The axis has no
runtime fields. This is a general mathematical point,
with no physical limits on temperature or distance.

For such a type A, use `A().point(reading)` or
`A.Point(reading)` to own one `Rational`. This preserves
the exact local reading. `point.value()` returns a copy.
Construction, copy and same-unit comparisons take
constant work and storage. Since the scale is positive,
ordering the readings gives the coherent order. Only
equivalent reduced point types admit implicit conversion.
Two points cannot be added.

* `A.Dim`, `A.Scale` and `A.Origin` are the dimension
  and the two canonical ratio types.
* `A.DeltaUnit` is the [linear unit](custom-dimensions.md)
  with the same scale. `A.Delta` is its quantity type.
  An offset applies to points only.
* Writing appends the scale and dimension followed by
  ` @ ` and the origin. A point prefixes the local
  reading and encloses the unit in brackets. Allow
  O(rank + output bytes) work and writer storage.

See the [room temperature example](../examples/affine_unit.mojo)
and [representation tests](../tests/test_affine_unit.mojo).

## E378 · Absolute conversion

Use `a.to(B())` to obtain a new B point or
`A().convert(x, B())` to obtain a reading for x
in A. The compiler requires the same system and
dimension. No input changes. For source scale s,
origin h, destination scale t and origin k the
new coordinate is

```text
y = x·s/t + (h−k)/t
```

Multiplying by t and adding k recovers the original
coherent coordinate. For equal origins omit the
offset term entirely and use the exact linear converter.

For unequal origins, reduce the scale ratio and
offset at compile time. Cross-cancel before forming
the offset product and take the least common
denominator C, giving (A·x + B)/C. The initial
origin difference uses two signed products with
positive denominators, so even their difference
has magnitude less than 2¹²⁷. Guard multiplication
of the reduced terms before taking the common
denominator. Use this map only when A, |B| and C
are at most 2⁶³−1. For a reading r/q both A·r + B·q
and C·q then fit in signed 128 bits. The numerator
shares exactly gcd(A,q) with q since gcd(r,q)=1.
Remove this factor, then cancel against C to get
a canonical fraction, even for zero.

Larger coefficients use separate exact scale and
shift operations with cross-cancellation. A failed
intermediate can still cancel. Recompute the entire
expression with [wide rational arithmetic](../big-rational.md)
when a component overflows. Raise `RationalError.overflow`
only if the final reduced numerator or positive
denominator cannot be stored.

A constant number of gcd reductions on machine
terms of magnitude at most M costs O(log(1+M))
word operations in the ordinary path, with no
allocations. The fallback can allocate. Each term
is a product or sum of a fixed number of 64-bit
fractions, so bit length stays O(log(1+M)) with
a fixed bound for these types. See the [temperature
conversion](../examples/affine_conversion.mojo) and
[exact checks](../tests/test_affine_conversion.mojo).

## E379 · Subtract points

`a - b` returns the displacement from b to a in
the **left point's linear unit**. Both must have
the same dimension and system. The inputs are
borrowed and the result owns one rational. For
example, boiling minus freezing in Celsius gives
100 kelvin, while reversing the order and using
Fahrenheit first gives −180 Fahrenheit degrees.
The two displacements sum to zero after scaling.

In the same unit, subtract the readings directly.
Otherwise convert b to a's coordinate and subtract.
The common origin then cancels. If the converted
coordinate overflows, compute that expression in
wide fractions before narrowing the difference.
As in E378, only an unrepresentable reduced answer
raises overflow, with the same work and storage bounds.
See the [sensor readings](../examples/point_difference.mojo)
and [difference tests](../tests/test_point_difference.mojo).

## E380 · Translation

For a point a and a linear quantity v of the same
dimension and system, `a + v`, `v + a` and `a - v`
produce points in a's coordinate. Operands are
borrowed and unchanged. With local reading x,
displacement reading y and respective scales s
and t, the new reading is x ± y·t/s. The origin
never enters this expression. Subtract directly
so that y can have the minimum signed numerator.
Apply the E378 error, work and storage bounds to
the final reading, even if y·t/s alone would
overflow. See the [survey example](../examples/point_translation.mojo)
and [translation tests](../tests/test_point_translation.mojo).
