# Static ratios

[Declaration](../examples/static_ratio.mojo) · [Arithmetic](../examples/ratio_arithmetic.mojo) · [Ordering](../examples/ratio_order.mojo) · [Common ticks](../examples/ratio_gcd.mojo) · [Review](e-series/review-wave41.md)

Use `StaticRatio[n, d]()` when both integers are known at compile
time. The denominator defaults to one. The type exposes `numerator`
and `denominator` in lowest terms with the sign on the numerator.
Zero is always 0/1. Write a value to get a decimal integer or `n/d`.

```mojo
from datastructures import StaticRatio


def main():
    comptime frame = StaticRatio[1001, 30000]()
    comptime sample = StaticRatio[1, 48000]()
    comptime Tick = type_of(frame.gcd(sample))
    comptime assert Tick.numerator == 1 and Tick.denominator == 240000
    print(frame / Tick(), sample / Tick())  # 8008 5
```

`+`, `-`, `*` and `/` return new constants. Compare any two
ratios using the six ordinary comparison operators. An equivalent
spelling may initialize an explicitly typed constant. Unequal
values cannot be assigned to each other's types.

`x.gcd(y)` finds a common tick. When at least one argument is
nonzero this is the greatest positive fraction that divides
both values into integral counts. Signs do not affect its value.
Two zeros give zero.

Both input terms and both reduced result terms must fit `Int`.
On a 64-bit target this includes −2⁶³. For example, `2/−2⁶³`
reduces to `−1/2⁶²`. The denominator of `1/−2⁶³` would be
2⁶³ and fails at compile time. Zero denominators, division by
zero and unrepresentable answers also fail at specialization.
Each intermediate result in a chain must satisfy these rules.

There is no payload, allocation or borrowed data. Specialization
takes a logarithmic number of Euclidean steps for reduction and
constant work for comparison at fixed word size. Runtime output
costs scale with the printed digits. For arbitrary runtime
fractions use [BigRational](big-rational.md).
