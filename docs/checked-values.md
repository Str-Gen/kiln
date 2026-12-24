# Exact fixed-width arithmetic

Use a [rational](../examples/rational.mojo) when a reduced fraction is
the result. Use [checked integers](../examples/checked_integer.mojo)
when each operation must fit a specific integer type. All APIs own their
results and leave arguments intact, including on failure.

## Reduced fractions

`Rational` names `FixedRational[DType.int64]`. For narrower signed
storage pass `.int8`, `.int16` or `.int32` explicitly to `FixedRational`.
The default constructor returns 0/1. `Q(a)` denotes a/1 and `Q(a,b)`
reduces a/b, making the denominator positive. Zero always becomes 0/1.
`numerator()` and `denominator()` return values in the storage type.
Formatting writes both components, including /1. Equality and hashing use
the same two canonical components. Strict order compares exact products
a·d and c·b for a/b and c/d. The type implements `Comparable`, `Hashable`,
`Writable` and `ImplicitlyCopyable`.

`RationalError.zero_denominator` rejects b = 0. Division by zero and the
reciprocal of zero raise `division_by_zero`. Any operation whose **reduced**
numerator or positive denominator is out of range raises `overflow`.
For example `Rational(Int64.min, Int64.min)` gives 1/1 while
`Rational(1, Int64.min)` overflows. A nonzero value can have a reciprocal
outside the representation. Unary minus checks the signed minimum.

| Operation | Worst-case word operations | Auxiliary memory |
|---|---|---|
| Default, read, compare, copy, hash, write, negate, `reciprocal()` | O(1) at fixed precision | O(1) |
| Normalize, `+`, `-`, `*`, `/` | O(1 + log(M+1)) for maximum input magnitude M | O(1) |
| `compare_rationals[w](lhs,rhs)` | O(n) for n pairs | O(w) plus n output bytes |

Batch comparison accepts equal-length borrowed spans, even the same span.
It returns an independent `List[Int8]` of −1, 0 or 1 for less, equal and
greater in order. Unequal lengths raise `length_mismatch` before allocation.
Empty inputs give an empty list. Widths 1 (default), 2, 4, 8 and 16 count
pairs. The SIMD path collects fields without assuming struct padding,
widens each operand, compares cross products and stores full groups at
byte alignment. The tail uses scalar comparisons.

### Bounds and reduction

Let B be the magnitude of the signed minimum. Every numerator magnitude
is at most B and every canonical denominator is between 1 and B−1.
One doubled signed type, selected by `_twice` at compile time, suffices.
The magnitude of a product is at most B². The sum or difference of cross
products has magnitude at most 2B(B−1), strictly below 2B². This leaves
room to take the absolute value or move a sign before narrowing.

- Construction divides by the [unsigned gcd](e-series/integer-factors.md).
  The only factor outside the positive storage range is B itself. Its
  only input multiples are 0 and −B, so division gives 0 or −1 directly.
- For a/b ± c/d put g = gcd(b,d), u = b/g, v = d/g. Then
  N = av ± cu and D = ud. Every prime dividing u divides neither a nor v,
  hence cannot divide N. The symmetric argument holds for v. Only g can
  supply a common factor. Divide both components by gcd(g, |N| mod g).
  Coprime denominators skip this second gcd. Subtraction never negates
  a storage-width operand.
- Multiplication cancels gcd(|a|,d) and gcd(|c|,b) before multiplying.
  Division swaps c and d after the zero check. The same cancellation
  uses unsigned magnitudes even for signed minima. The four remaining
  numerator-denominator pairings are coprime. Normalize the sign and
  check the reduced bounds.

Pinned `std.math.gcd` is a useful check where its `Int` result fits.
Kiln's `RationalPoint` stores two coordinates over a shared denominator
for geometric results. This scalar value has independent reduction,
ordering, arithmetic and overflow semantics.

## Checked operations

Choose `CheckedOp.add`, `subtract`, `multiply`, `trunc_divide`,
`trunc_remainder`, `floor_divide` or `modulo` at compile time. Operand
types must agree. Signed and unsigned 8, 16, 32 and 64 bit lanes are
supported. Division and remainder share the rule r = a − bq. For −13
and 5, truncation gives q = −2 and r = −3, floor gives q = −3 and r = 2.
Both quotients of the signed minimum by −1 overflow. Both remainders
are zero. A zero divisor always fails an active division or remainder.

| Interface | Success | Failure |
|---|---|---|
| `checked_integer[op](a,b)` | One scalar | Raise `IntegerArithmeticError` at index 0 |
| `checked_lanes[op](a,b[,active])` | `CheckedLanes` contains `values` and two disjoint masks | Failed lanes keep a and set `overflow` or `division_by_zero` |
| `checked_integers[op,w](lhs,rhs[,active])` | Independent result list in input order | Raise `length_mismatch` first or `overflow(i)` / `division_by_zero(i)` at the first failing active row |

Omitting the mask activates every lane. Inactive rows copy the left value
and report no error. Vector masks use Boolean lanes. The list interface
borrows equal-length spans with an optional Boolean span. Inputs can
overlap. Empty batches return an empty list and no partial list escapes
an exception. Scalar cost is O(1), a group uses O(w) word operations
and scratch, a batch uses O(n) work and output plus O(w) scratch. The
group width is inferred. Batch widths are 1 (default), 2, 4, 8 and 16.

Signed addition overflows when both inputs differ in sign from the
wrapping sum. Subtraction checks opposite inputs and a change of sign
from the left operand. Unsigned operations test carry or borrow.
Multiplication tests an exact doubled product by narrowing and widening
it back. Before division, replace every zero or exceptional divisor by
one, including masked lanes. This also produces the exact zero remainder
at the signed minimum divided by −1. A failure mask and the lowest set
bit give the earliest invalid lane independently of error category.
The last incomplete group uses the same width-one rules. Full loads
and stores require only element alignment.

The pinned stdlib supplies scalar and SIMD arithmetic, casts and
`try_cast`. Kiln adds explicit fault masks, suppression of inactive
faults and ordered batch failure. See the [comparison protocol](references.md#checked-values-and-packed-mask-panels)
and [wave review](f-series/review-wave07.md) for the signed-minimum
remainder discrepancy with Boost and full-range checks.

Run `pixi run test-rational`, `pixi run test-checked-integer` and the
matching `example-rational` and `example-checked-integer` tasks.
