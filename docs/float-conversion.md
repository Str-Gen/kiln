# Checked casts to floating-point types

[Integer example](../examples/integer_to_float.mojo) · [Integer grid model](../tests/test_integer_to_float.mojo) · [Casts to integers](numeric-conversion.md)

Use `checked_float_cast[target](x)` to return a new IEEE binary16,
binary32 or binary64 scalar. Supply `.float16`, `.float32` or
`.float64` as the target. The input is borrowed without mutation.
One conversion costs O(1) work and space for these fixed types.

## Integer inputs

Accept signed and unsigned 8-, 16-, 32-, 64- and 128-bit integers.
The mathematical input must lie in the closed finite interval of
the destination. Otherwise raise `NumericConversionError` with
`negative_overflow(0)` or `positive_overflow(0)` according to
direction. A finite input inside the interval rounds directly to
nearest, ties to even. This permits precision loss. Integer zero
converts to positive zero.

The greatest finite binary16 value is 65,504. Binary32 has 24
significant bits and its greatest finite value as an integer is
(2²⁴−1) × 2¹⁰⁴. Only UInt128 can cross that bound. Binary64
covers all supported integers. Check constraining endpoints in
the source type before conversion. This rejects 65,505 even though
it would round to a finite half value. Direct conversion also
avoids losing the low bit of 2⁶³+2³⁹+1 through binary64 before
rounding it to binary32.

## Floating inputs

[Direct narrowing](../examples/float_narrowing.mojo) · [Midpoint tests](../tests/test_float_narrowing.mojo)

The same scalar operation accepts any of the three target formats
as a source. Reject infinity and NaN with `nonfinite(0)` even for
identity and widening conversions. Check exact finite endpoints
before narrowing, using the destination maximum widened into the
source format. Both endpoints fit exactly. Round once, allowing
subnormals and underflow to signed zero. Preserve the sign of
zero even across widening. The same constant work and space
bounds apply. Scalar casts and the pinned stdlib's `SIMD.cast`
agree for finite in-range inputs.

## Precision and overflow policies

[Policy example](../examples/float_cast_mode.mojo) · [Grid and clipping tests](../tests/test_float_cast_mode.mojo)

`checked_float_cast[target, mode](x)` selects a `FloatCastMode`
at compile time. Every mode rejects infinity and NaN. The cost,
ownership and signed-zero behavior are unchanged.

| Mode | Finite out of range | In range but not representable |
|---|---|---|
| `.nearest` (default) | Directional error | Round once, ties to even |
| `.exact` | Directional error | `NumericConversionError.inexact(0)` |
| `.saturating` | Clip to the nearer finite endpoint | Round once, ties to even |

A finite float is exactly representable if widening its narrowed
value recovers the source. Integers need a different check because
the rounded result may lie outside the source range. Count bits
from the least set bit of the magnitude through the greatest.
That span must fit the precision including the implicit leading
one. Zero always fits. For instance, −2¹²⁷ is exact in binary32,
while UInt64.max rounds up to 2⁶⁴.
