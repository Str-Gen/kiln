# Exact fractions

[`BigRational(numerator, denominator)`](../examples/big_rational.mojo)
stores the exact ratio in lowest terms with a positive denominator.
Pass two `Int` values or two [`BigInt`](big-integer.md) values.
Machine inputs default to zero and one. For example, `BigRational()`
is zero and `BigRational(7)` is seven. Pass owned big integers with
`^` to move them or use `.copy()` to keep a separate value.

Use `numerator()` and `denominator()` for constant-time read-only
references. They name component storage in the owner. Replacing
the owner updates that storage. Copy a component to save a snapshot.
A reference cannot outlive a move or destruction of the owner.

The only representation of zero is 0/1. Only zero converts to false.
`sign()` returns −1, 0 or 1. Equivalence, ordering and hashing are
exact. Printing omits the slash and denominator for integers.

## Arithmetic

Use [`+`, `-` and negation](../examples/fraction_sum.mojo) and
[`*`, `/` and `reciprocal()`](../examples/fraction_product.mojo).
Each result owns its components. A zero denominator raises
`BigRationalError.zero_denominator`, even for zero over zero.
Inverting or dividing by zero raises `division_by_zero`.

## Binary64

[`BigRational.from_float64(x)`](../examples/fraction_float.mojo)
returns the exact value stored in the finite binary64 input.
Both signed zeros become 0/1. A NaN or infinity raises `nonfinite`.
Converting the binary64 value 0.1 therefore gives
3602879701896397/36028797018963968. Construct `BigRational(1, 10)`
for the exact decimal fraction.

`to_float64()` rounds to the nearest binary64 value with ties going
to the even significand. Underflow may produce a signed zero and
overflow produces a signed infinity. The subnormal grid is taken
into account in the first rounding decision.

## Costs

Let n count all input 32-bit words. Copy, negation, inversion,
equality and hashing take O(1+n) time. Copy, negation and inversion
use O(1+n) output space. Equality and hashing take constant scratch
space. Truth, sign and component access are constant time.

Construction from components, order comparisons and the four
binary operations take O(M(n) log n) worst-case time and O(1+n)
storage. M(n) is the time of an [integer product](big-integer.md#costs).
Below its cutoffs the integer arithmetic is quadratic. Allocations follow `BigInt`
and standard library limits. Formatting uses the same decimal
conversion as the component integers. Conversion from binary64
has fixed bounds. Conversion to binary64 uses O(1+n) time and
space since the required shifts and quotient length are bounded.

[Reduction and rounding evidence](e-series/review-wave39.md) ·
[Boost.Multiprecision](references.md#boostmultiprecision-exact-fractions)
