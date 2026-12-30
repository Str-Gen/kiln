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
