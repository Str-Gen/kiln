# Arbitrary-precision integers

[`BigInt`](../examples/big_integer.mojo) stores a signed integer whose
magnitude can grow as needed. Construct it from an `Int`, including
`Int.min`, or use `BigInt.from_unsigned` for the full `UInt64` range.
`BigInt()` is zero. `x.to_int()` returns the exact machine value or
raises `BigIntError.out_of_range`. Storage follows the standard
library's list capacity and allocation limits.

Use `+`, `-`, unary minus and [`*`](../examples/big_product.mojo).
Each operation owns its result and leaves both operands unchanged.
`x.magnitude()` returns a nonnegative copy. `x.sign()` is −1, 0
or 1. `x.bit_length()` counts significant magnitude bits. Only zero
converts to false and has length zero. Normalized values support
ordering and hashing. Equal integers hash alike regardless of input
base or padding.

## Text

[`BigInt.parse(text, base=10)`](../examples/big_radix.mojo) consumes
the complete string. A leading plus or minus is optional. Supply
one or more ASCII digits in base 2 through 36, accepting either
case for letters. Leading zeros are allowed. Whitespace, base
prefixes and separators have no special treatment. An unsupported
radix raises `BigIntError.invalid_base` before syntax is examined.
Empty, sign-only and malformed input raise `invalid_syntax`.

`x.to_string(base=10)` returns lowercase digits without a prefix,
unnecessary leading zeros or a plus sign. Invalid bases raise
`invalid_base`. Printing uses the same canonical decimal spelling.

## Magnitude bytes

[`BigInt.from_magnitude(bytes, big_endian=True, negative=False)`](../examples/big_bytes.mojo)
copies a borrowed byte span. Empty input and all-zero data both
represent zero, even with `negative=True`. High padding is ignored.
`x.magnitude_bytes(big_endian=True)` returns an independent list
of bytes without the sign, shortest possible except that zero is
one zero byte. Supply `big_endian=False` for low byte first. Send
the sign separately when a round trip must preserve negative values.

## Costs

Let m and n count 32-bit words. Write d for the digit or byte count.

| Operation | Time | Storage including result |
|---|---|---|
| Machine conversions, sign, bit length, truth | O(1) | O(1) |
| Copy, magnitude, unary minus, hash | O(n+1) | O(n+1) for values, O(1) for hash |
| Compare | O(1 + min(m,n)) | O(1) |
| Add or subtract | O(1 + m + n) | O(1 + m + n) |
| Multiply | O(1 + mn) | O(1 + m + n) |
| Byte transfer or text in bases 2, 4, 8, 16, 32 | O(d+1) | O(d+1) |
| Other text bases | O(1 + d²) | O(d+1) |

[Implementation and measurements](e-series/review-wave37.md) ·
[Boost.Multiprecision](references.md#boostmultiprecision-integer-arithmetic)
