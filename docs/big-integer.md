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

## Quotients and remainders

[`x.div_rem(d)`](../examples/big_division.mojo) rounds the quotient
toward zero. The remainder is zero or has the sign of x.
`x.floor_div_rem(d)`, `x // d` and `x % d` use the floor quotient,
so a nonzero remainder has the sign of d. Both pairs satisfy
x = qd + r with |r| < |d|. Dividing by zero raises
`BigIntError.division_by_zero`. For −7 divided by 3 these rules
give (−2, −1) and (−3, 2), respectively.

## Greatest common divisors and powers

`x.gcd(y)` is the nonnegative greatest common divisor, with zero as
identity. `x.pow(k)` or `x ** k` squares repeatedly for an `Int`
exponent k ≥ 0. Zero to the zero is one. A negative exponent raises
`negative_exponent`, and a result too long for an `Int` bit count
raises `out_of_range`.

## Bits and square roots

[Shift](../examples/big_shifts.mojo) left by an `Int` count to
multiply by the corresponding power of two. Right shift rounds
down. Shifting away every magnitude bit gives −1 for negatives
and zero otherwise. Negative counts raise `invalid_shift`.
A left shift whose new bit length would exceed `Int.max` raises
`out_of_range`. Storage limits still apply to smaller counts.

[Bitwise](../examples/big_bitwise.mojo) `&`, `|`, `^` and `~`
use unlimited two's-complement sign extension. Thus `~x` equals
`-x - BigInt(1)` regardless of magnitude.

[`x.sqrt_rem()`](../examples/big_sqrt.mojo) returns the floor
square root s and exact residual x − s², between 0 and 2s
inclusive. A zero residual identifies a perfect square.
Negative inputs raise `negative_radicand`.

## Costs

Let m and n count 32-bit words. Write d for the digit or byte count.

| Operation | Time | Storage including result |
|---|---|---|
| Machine conversions, sign, bit length, truth | O(1) | O(1) |
| Copy, magnitude, unary minus, hash | O(n+1) | O(n+1) for values, O(1) for hash |
| Compare | O(1 + min(m,n)) | O(1) |
| Add or subtract | O(1 + m + n) | O(1 + m + n) |
| Multiply, M(m,n) | O(n log m) for long inputs, see below | O(1 + m + n) |
| Byte transfer or text in bases 2, 4, 8, 16, 32 | O(d+1) | O(d+1) |
| Other text bases | O(1 + M(d) log d) | O(d+1) |
| Divide n words into a k-word quotient | O(1+nk), then O(max(n,k)/s · M(s) log s) for s = min(n,k) | O(n+k+1) |
| Greatest common divisor, m ≤ n words | O(1+n+mn), then O(n/m · M(m) log m) | O(m+n+1) |
| Power with an r-word result | O(M(r) + log k) | O(r+1) |
| Shift n words left by k bits | O(1+n+⌈k/32⌉) | O(1+n+⌈k/32⌉) |
| Shift right or complement | O(n+1) | O(n+1) |
| Binary bitwise operation | O(m+n+1) | O(m+n+1) |
| Square root and residual | O(M(n) log n) | O(n+1) |

For m ≤ n words, multiplication uses the O(mn) schoolbook method below
64 words in the shorter factor, Karatsuba's O(n m^0.585) method up to
10,240 words and then a transform modulo 2⁶⁴ − 2³² + 1 in O(n log m).
The transform holds products up to 2³¹ words. Karatsuba halves larger
factors until they fit. Longer factors are cut into blocks near the
size of the shorter one.

Division uses long division while the divisor or quotient has fewer
than 160 words, and otherwise Burnikel and Ziegler's recursion on half
blocks. M(s) is the cost of an s by s word product. A short quotient
comes from the leading words alone and is then corrected.

The greatest common divisor uses Lehmer's batches of Euclidean steps
while the smaller operand has fewer than 400 words. Longer pairs use
a recursive half-gcd. It finds the steps from the leading halves and
applies them to the full operands with a few products.

Text in other bases converts blocks of up to 64 to 512 words directly
in quadratic time. Longer values split at powers of the base into
halves.

[Division, bits and roots](e-series/review-wave38.md) ·
[Implementation and measurements](e-series/review-wave37.md) ·
[Boost.Multiprecision](references.md#boostmultiprecision-integer-arithmetic)
