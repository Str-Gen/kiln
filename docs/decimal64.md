# Finite decimal arithmetic

See [ExtendedDecimal64](decimal-special.md) for signed zeros, infinities and NaNs.

[Prices](../examples/decimal64.mojo) · [Addition](../examples/decimal_sum.mojo) · [Text](../examples/decimal_text.mojo) · [Rounding](../examples/decimal_quantize.mojo) · [Review](e-series/review-wave42.md)

`Decimal64(coefficient, exponent)` represents the coefficient times
ten to the exponent. The exponent defaults to zero. A price of
12.50 can be entered as `Decimal64(1250, -2)` or parsed from text.
Use [binary64 conversion](decimal.md) to read or write a `Float64`.

```mojo
from datastructures import Decimal64


def main() raises:
    var price = Decimal64.parse("12.50")
    var discount = Decimal64(75, -2)
    print(price - discount)  # 11.75
    print(Decimal64.parse("10.125").quantize(-2))  # 10.12
```

## Precision and scale

The signed coefficient has up to 16 decimal digits. The exponent
of its last digit is in [−398, 369]. The smallest positive value
is 10⁻³⁹⁸ and the largest is 9.999999999999999 × 10³⁸⁴.
The two machine integers returned by `coefficient()` and `exponent()`
describe the stored value exactly. Keep trailing zeros where the
precision and exponent range allow. Zero keeps a scale clamped
to this range and has a single sign.

The name specifies decimal64 precision and exponent limits. The
in-memory representation uses two `Int` fields. There is no IEEE
interchange encoding, infinity, NaN, exception flag state or dynamic
rounding mode. Inputs and operations round once to the nearest
representable value with an even last digit on a tie. Small results
can round to zero. Overflow raises `Decimal64Error.overflow`.

Comparisons use numeric values. Thus 0.1 and 0.10 are equal while
their exponents differ. Unary negation preserves the scale.
Addition and subtraction prefer the finer of the two exponents.
A carry can require a coarser scale. Exact cancellation retains
the finer exponent.

`quantize(e)` fixes a required exponent. A coarser quantum may
round. Requesting more digits than fit raises `precision` even
if the old value is representable at its original scale. An
exponent outside [−398, 369] raises `invalid_quantum`, including
for zero.

## Text and cost

`Decimal64.parse(text)` requires one complete ASCII number. It
allows an optional sign, at most one decimal point and at least
one digit. An optional `e` or `E` requires a signed or unsigned
decimal integer. Spaces, separators, suffixes and incomplete
exponents raise `invalid_syntax`. Parsing takes linear time and
constant extra space. The input is borrowed only for the call.

Writing preserves the stored terms, including the scale of zero.
Use plain form for nonpositive exponents when the most significant
digit has exponent at least −6. Otherwise use scientific form
with one leading digit, lowercase `e` and an unpadded exponent.
For example, `Decimal64(-120, 3)` prints as `-1.20e5`.

Arithmetic, comparison, quantizing and writing have bounded time
and constant scratch space at this precision, excluding writer
costs. Results are independent values. No runtime operation
depends on a C++ library.

## Products, quotients and stepping

[Product](../examples/decimal_product.mojo) · [Division](../examples/decimal_division.mojo) · [Fused result](../examples/decimal_fma.mojo) · [Neighbors](../examples/decimal_neighbors.mojo) · [Review](e-series/review-wave43.md)

`x * y` prefers the sum of the input exponents. `x / y` prefers
their difference when the result is exact and extends the
precision as needed. For example, 1 divided by 8 gives 0.125 and
1.00 divided by 2 gives 0.50. Division by zero, including zero
over zero, raises `Decimal64Error.division_by_zero`.

Use `x.fma(y, z)` to round the combined product and sum once. This
can recover digits lost in a separate multiplication. For x equal
to 1 + 10⁻¹⁵ and y equal to 1 − 10⁻¹⁵, multiplying and subtracting
one gives zero. Fusing the same operations gives −10⁻³⁰. Even if
the intermediate product would overflow on its own, the fused
operation succeeds when the final result fits.

`x.next_up()` and `x.next_down()` step to the immediately adjacent
numeric value. Equal values with different scales have the same
neighbors. Around zero and throughout the subnormal range a step
is 10⁻³⁹⁸. The spacing changes at powers of ten. Stepping beyond
either finite endpoint raises `overflow`.
