# Elementary differences

These Float64 operations keep small differences that can disappear
when an intermediate result rounds to one.

| Scalar | Expression | Batch call | Example |
|---|---|---|---|
| `powm1(x, y)` | xʸ − 1 | `powm1_many[width](xs, ys)` | [Small exponent](../examples/powm1.mojo) |
| `pow1p(x, y)` | (1+x)ʸ | `pow1p_many[width](xs, ys)` | [Small increment](../examples/pow1p.mojo) |
| `sqrt1pm1(x)` | √(1+x) − 1 | `sqrt1pm1_many[width](xs)` | [Near zero](../examples/sqrt1pm1.mojo) |
| `sinhc(x)` | sinh(x)/x, extended to 1 at zero | `sinhc_many[width](xs)` | [Even function](../examples/sinhc.mojo) |

For instance, `pow1p(1e-20, 1e20)` is approximately 2.71828.
Forming the base in binary64 before raising it to that power gives
exactly one. For a negative base, supply an integral exponent. Zero
to the zeroth power gives one. Underflow may yield a subnormal or
zero. The square-root difference requires x ≥ −1.

Batch calls borrow possibly overlapping immutable spans and return
a fresh list in order. Use width 1 (default), 2, 4 or 8. Empty input
produces an empty list. No references escape. Scalar calls use constant
time and space. A batch uses O(n) work and output with O(width) scratch.

## Errors

An unequal pair of lengths raises `SpecialFunctionError.length_mismatch()`
before evaluating elements. At the first failing zero-based position i
(zero for a scalar), `nonfinite_argument(i)` rejects NaN or infinity,
`domain(i)` rejects a non-real result, `pole(i)` flags a zero base with
a negative exponent and `overflow(i)` flags a nonfinite result. No
partial output is returned.

[Method, accuracy and timings](e-series/review-wave54.md)
