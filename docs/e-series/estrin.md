# E036 · Estrin polynomial evaluation

[Example](../../examples/estrin.mojo) · [Tests](../../tests/test_estrin.mojo) ·
[Implementation](../../src/datastructures/estrin.mojo) · [Benchmark](../../benchmarks/estrin.mojo)

`estrin_evaluate[R](coefficients, x)` accepts a fixed array of n coefficients
in increasing power order and one point. The compiler infers n. Supply
the [arithmetic policy](polynomial.md#coefficient-policy) explicitly.
An empty array gives zero. The policy normalizes the point even if the
polynomial is constant or empty. It checks every arithmetic operation.
Inputs remain unchanged and no reference to them escapes.

`estrin_evaluate_many[width](coefficients, Span(points))` evaluates one
Float64 array at m points. It returns an independent list in input order.
Each lane processes an entire polynomial at its own point. Use a positive
power-of-two width, for example `simd_width_of[Float64]()`. Width one is
the default. Complete blocks use scalar-aligned loads, so an offset span
is valid. The tail uses the identical operation tree at width one. The
coefficients are validated once even for zero points. Zero coefficients
in an empty array produce one zero per point.

## Grouping and bounds

For four coefficients the first level forms a₀ + a₁x and a₂ + a₃x.
The second combines these two results with multiplier x². More generally
each level holds the coefficients of the same polynomial in a new variable
y. Replace every pair (a,b) by a + by, carry any final unpaired value, and
replace y by y². This preserves the value in exact arithmetic. Only square
when another reduction is needed. A linear polynomial can therefore be
evaluated near the largest finite Float64 without squaring its argument.

After the first step, ceil(n/2) work slots suffice. Writing outputs in
increasing index order cannot overwrite a future input. Each level halves
the live count, rounding up. The level count is known at compile time.
This gives O(n+1) work, O(log(n+1)) arithmetic depth for nonempty input
and O(n+1) temporary coefficients. The array length determines stack
storage. Use [runtime-sized Horner](polynomial.md) for a polynomial whose
coefficient count is unsuitable for a fixed array. The batch operation
uses O(n+m+nm+1) scalar work, O((n+1) × width) scratch and O(m+1) owned
result space. The grouping follows the coefficient identity in CLRS,
fourth edition, chapter 30.

## Rounding and errors

Use `--fp-mode contract=off` with finite inputs. The Float64 kernel
uses separate multiplication and addition. Every computed intermediate
feeds the result through those operations. An infinite or NaN intermediate
therefore leads to a nonfinite final value in that lane, which raises.
Underflow rounds normally, and a zero result is returned as +0.
A failed batch publishes no partial list. The array's physical length
controls grouping. Even a high zero coefficient may cause an intermediate
square to overflow. Trim unnecessary trailing zeros before a call when
the distinction matters.

The [pinned Mojo helper](https://github.com/modular/modular/blob/10bc34d0f7556a865a901890a862fc7d1e4fe06b/Mojo/stdlib/std/math/polynomial.mojo)
uses fused Horner evaluation and compile-time coefficients. Native tests
compare both scalar and vector results with that helper on bounded points
using absolute error ≤ 10⁻¹² + 10⁻¹² × |reference|. Other fixtures require
bit-identical scalar and batch outputs, direct integer power sums and
correct rejection of overflow or nonfinite inputs. Those budgets describe
the tested ranges. Cancellation and reassociation can produce much larger
differences in general. See [Boost.Math panels](../references.md#polynomial-panels).
