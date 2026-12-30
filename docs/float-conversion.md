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

## Lane diagnostics and batches

[Active mask example](../examples/float_cast_lanes.mojo) · [Offset and mask tests](../tests/test_float_cast_lanes.mojo)

`float_cast_lanes[target, mode](values, active)` returns an owned
`FloatCastLanes[target, width, mode]`. Omit the active mask for
all lanes. Inactive lanes have positive zero and all flags clear.
Every active input has at most one flag, independent of the mode.
`below` and `above` classify finite outliers, `nonfinite` covers
NaN and infinities and `inexact` marks only in-range losses.
`errors()` selects the lanes rejected by the mode. Rejected lanes
have positive zero, accepted lanes have their scalar result.
Both operations take O(width) work and space and never throw.

`checked_float_cast_many[target, width, mode](values)` borrows an
immutable span, returning an independent list in input order,
including an empty list for empty input. A result byte count
exceeding Int.max raises `size_overflow()` before allocation.
Otherwise report the first rejected input using a zero-based index
relative to the span. No partial result escapes. Both APIs preserve
inputs, accept widths 1, 2, 4, 8 and 16 and default to `.nearest`.
The batch default width is one. Cost is O(n+1) worst-case work and
output, O(width) scratch.

Each group excludes inactive, nonfinite and out-of-range values
before the cast. This avoids converting an unrepresentable
magnitude even when the resulting lane would be ignored. Check
precision only on the remaining values. Clipping uses the original
directional flags. Thus each lane has the corresponding scalar
outcome independently of neighboring data.

Complete groups are loaded and stored with element alignment.
The final suffix is processed one element at a time. At each step
the stored prefix agrees with scalar conversion and contains no
rejected input. On a failure locate the least set bit of the
rejection mask ordered by lane, then add the prefix length. This
is the first failing index by the loop invariant method in CLRS,
*Introduction to Algorithms*, fourth edition, section 2.1.

## Specializations

A batch of integers known at compile time to fit the target, with
no possible precision error under the selected policy, needs no
validation pass. Initialize the result once with direct vector
casts. Other batches validate their first group before allocating.
A short input uses the width-one path. These choices preserve
the same earliest failure and empty-span behavior.

For binary64 to binary16 keep width one as the direct scalar
conversion. Wider groups use a binary32 intermediate with a sticky
low bit. Keep 23 of the 52 fraction bits and set the lowest
retained bit if any of the discarded 29 bits is one. In the
binary16 rounding range, every binary16 midpoint is exactly
representable as a binary32 value with a zero low bit. Truncation
plus this sticky bit therefore preserves an exact midpoint and
keeps every other value on its original side of each midpoint.
The smallest positive midpoint is 2⁻²⁵. Still smaller values
cannot cross it, even when the binary32 intermediate underflows.
The sign bit survives. The last conversion rounds to nearest even.
Compare recovered values to the original binary64 input when
computing the inexact flag.
