# Arithmetic on 128-bit words

See [integer text](integer-text.md) for parsing, formatting and bounded
output in bases 2 through 36.

Use the standard `Int128` and `UInt128` scalar types. All operations
on single words use bounded work and constant storage. Addition,
subtraction, multiplication and midpoint also accept SIMD values
of matching width and type. Each lane is independent. Count O(w)
work and temporary storage for width w.

## Saturation and midpoint

[`saturating_add(x, y)`, `saturating_subtract` and `saturating_multiply`](../examples/saturating_arithmetic.mojo)
return the exact result clamped to the operand range. For example,
multiplying `Int128.min` by −1 yields `Int128.max`. Unsigned
subtraction stops at zero.

[`integer_midpoint(x, y)`](../examples/integer_midpoint.mojo) rounds
the exact mean toward x. Reversing the arguments changes the answer
by one for a half-integer and leaves it unchanged otherwise. This
covers the entire range, including the two signed extremes.

## Rounded division

[`rounded_div_rem(x, y, rule)`](../examples/rounded_division.mojo)
returns q and r with x = qy + r and |r| < |y|. The optional
`DivisionRounding` argument selects the quotient. A zero divisor
raises `WideIntegerError.division_by_zero`. Dividing `Int128.min`
by −1 raises `WideIntegerError.overflow` for every rule.

| Rule | Quotient |
|---|---|
| `toward_zero` | Truncate, the default |
| `away_zero` | Round outward when inexact |
| `down`, `up` | Round toward negative or positive infinity |
| `euclidean` | Choose the quotient giving a nonnegative residual |
| `nearest_zero`, `nearest_away` | Nearest, with ties toward or away from zero |
| `nearest_down`, `nearest_up` | Nearest, with ties toward negative or positive infinity |
| `nearest_even`, `nearest_odd` | Nearest, with ties to the specified parity |

Signed operands give two `Int128` values. Unsigned operands give
a `UInt128` quotient and an `UnsignedResidual` with `negative`
and `magnitude` fields. Rounding 1 divided by `UInt128.max` up to
1 produces a negative residual of magnitude 2¹²⁸−2. Its magnitude
does not fit a signed 128-bit word. Zero always has a clear sign.
Use `r.wrapped()` to recover the residual modulo 2¹²⁸.

## Interchange

[Load and store](../examples/endian_128.mojo) exactly sixteen
bytes with `load_integer` and `store_integer`, using `.int128`
or `.uint128` and either byte order. The [field operations](endian.md)
support unaligned offsets and `swap_byte_order[128]`. The same
scalar fields work in [binary records](records.md). Payload length
prefixes retain their own limits.

[Bounds and measurements](e-series/review-wave40.md) ·
[Boost.Int128](references.md#boostint128-arithmetic-and-bytes)
