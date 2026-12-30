# E033 · Owned polynomials

[Example](../../examples/polynomial.mojo) · [Tests](../../tests/test_polynomial.mojo) ·
[Implementation](../../src/datastructures/polynomial.mojo) · [Benchmark](../../benchmarks/polynomial.mojo)

`Polynomial[R]` owns coefficients in **increasing power order**. For example,
[1, 2, 3, 0] represents 1 + 2x + 3x². Construct from a borrowed span or call
the empty constructor for zero. Coefficients are normalized individually.
Removing only trailing zeros preserves every power and makes the last
coefficient nonzero unless the polynomial is empty. The zero polynomial
has length zero and degree −1.

The inputs can be changed or destroyed immediately after construction.
All operations borrow their arguments without mutation. Copies and results
own their storage according to the coefficient policy. No interior reference
escapes, even from `coefficient(i)`. A rejected operation leaves its inputs
unchanged.

## Operations

Let n and m be the numbers of stored coefficients. Count a coefficient
operation, copy and destruction as constant time. Include the actual costs
of a custom type separately.

| Call | Behavior | Worst-case work | Space |
|---|---|---|---|
| `Polynomial[R]()` | Zero | O(1) | O(1) |
| `Polynomial[R](Span(a))` | Copy, normalize and trim t inputs | O(t+1) | O(t+1) owned, including capacity after trimming |
| `p.copy()` | Independent coefficient copies | O(n+1) | O(n+1) owned |
| `len(p)`, `p.degree()` | Count or highest nonzero power | O(1) | O(1) |
| `p.coefficient(i)` | Reject negative i, return zero above the degree | O(1) | One value |
| `p.add(q)`, `p.subtract(q)` | Combine the common prefix and handle the unmatched tail | O(max(n,m)+1) | O(max(n,m)+1) owned |
| `p.multiply(q)` | Convolution, zero if either input is zero | O(max(n,m) log min(n,m) + 1) for prime fields and small checked integers, otherwise O(nm+1) | O(n+m+1) owned, O(1) for a zero factor |
| `p.evaluate(x)` | Horner evaluation, including validation of x for zero | O(n+1) | O(1) scratch |

A direct multiplication adds aᵢbⱼ to coefficient i+j exactly once per pair.
`PrimePolynomialField` instead uses number-theoretic transforms modulo
P = 2⁶⁴ − 2³² + 1 once the shorter factor has 96 terms, or 256 when sums
could reach P. In that case it splits every coefficient into 16-bit halves
so all sums stay below P. `CheckedIntPolynomialRing` uses one transform for
96 or more terms if t·max|a|·max|b| < 2⁶³ − 2³¹ for t = min(n,m). No
intermediate sum could then overflow, so the result and errors match the
direct loop. Other checked products and all floating products stay direct,
since a faster method would change overflow or rounding. A long factor is cut
into blocks near the length of the short one. The largest possible index is
n+m−2. Size checks precede result allocation.
For evaluation, after processing powers n−1 down to k the accumulator is
the suffix polynomial with its powers shifted down by k. Multiplying by x
and adding the next coefficient preserves the invariant. This is the dense
coefficient model of CLRS, fourth edition, chapter 30.

## Coefficient policy

`PolynomialRing` provides a copyable, deinitializable `Value`, an optional
compile-time constraint check `validate`, `zero`, `is_zero`, `normalize`,
`add`, `subtract` and `multiply`. Its optional `convolve` multiplies whole
coefficient lists. The default is the direct loop, and a ring can override it
with an equivalent faster method. Normalization accepts external inputs
or raises. The remaining operations consume canonical values by borrow
and return canonical results. Exact policies must obey the commutative
ring laws wherever operations succeed. Kiln checks signatures. Callers
supply the algebra and independent value semantics.

* `CheckedIntPolynomialRing` uses Int64 coefficients. Each sum, difference
  and product is widened to Int128 and checked before narrowing. A later
  cancellation cannot rescue an overflowing intermediate.
* `FloatPolynomialRing` uses separate rounded Float64 arithmetic with
  `--fp-mode contract=off`. Reject nonfinite inputs and results. Signed
  zeros normalize to +0. Finite underflow is allowed. Grouping and
  roundoff can affect the value and the stored degree.
* [Exact fields](polynomial-divmod.md) also support division. The tests
  include a custom residue ring and a heap-owned coefficient type.

The pinned [Mojo polynomial helper](https://github.com/modular/modular/blob/10bc34d0f7556a865a901890a862fc7d1e4fe06b/Mojo/stdlib/std/math/polynomial.mojo)
uses a compile-time coefficient span and fused Horner evaluation. Compare
exact dyadic cases directly in the native suite. Kiln also handles runtime
coefficient counts and checked arithmetic. See [blocked evaluation](estrin.md)
for independent groups and SIMD across points, and the [Boost.Math comparison](../references.md#polynomial-panels)
for the matched external domain.
