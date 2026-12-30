# Wide integer products

## Checked multiply-add

`checked_multiply_add(x, y, z)` computes the
mathematical product plus offset in each Int128
lane. All operands have the same type and width.
One out-of-range final value raises
`WideIntegerError.overflow` for the whole call.
For example, the signed minimum times −1 plus
−1 yields the signed maximum. The scalar spelling
uses width one. Values are independent and no
input is mutated. Time is O(w) for w lanes with
constant scratch in addition to the result.

The unsigned product of the raw words has four
base-2^64 digits. Add the upper digit of the low
partial product to the lower digits of both cross
terms, then pass that sum's carry to the two
upper digits. The middle sum needs at most 66
bits. All contributions to the high word are
nonnegative and the full product is below 2^256.

For signed inputs, write each operand as its
unsigned bits minus its sign bit times B = 2^128.
Multiplying the two expressions modulo B² shows
that each negative factor subtracts the opposite
raw factor from the high word. Add the offset to
the low word and add its carry minus the offset
sign bit to the high word. Every possible signed
product plus offset fits 256 signed bits. Thus
a result fits the requested word exactly when its
high word sign-extends the low one. Adding the
low word's sign bit to the high word tests this
condition by equality to zero modulo B. OR the
excess words across the whole group before
raising. Unroll groups up to width eight, then
use a loop to limit generated code size.

The same API accepts UInt128 groups. The upper
word must be zero and the lower word at most
`UInt128.max - z`. These conditions are necessary
and sufficient because both summands are nonnegative.

## Rounded product division

`rounded_product_div_rem(x, y, d, rule)` returns
a quotient q and residual r satisfying xy = qd + r
and |r| < |d|. Signed inputs return two Int128
values. The default rounds toward zero. Choose
any of the eleven `DivisionRounding` rules as
for `rounded_div_rem`. Euclidean rounding makes
the residual nonnegative. Ties in nearest modes
refer to the quotient. Zero divisors always raise
`WideIntegerError.division_by_zero`. Any rounded
quotient outside the result range raises
`WideIntegerError.overflow`. Both values are
independent, with no mutation or allocation.
Work and space are bounded by constants for
128-bit arguments.

Divide the full magnitude into high and low words.
A high word at least the divisor implies at least
2^128 in the quotient and no rounding mode can
recover it. With zero high word use native word
division. Use bit slicing for a power of two.
A single base-B digit divisor with B = 2^64
needs just two divisions of the current
remainder times B plus the next digit. Since
each remainder is smaller than the divisor,
each such dividend fits a word.

For a two-digit divisor, shift both operands
left equally until the divisor D = vB+w has
v ≥ B/2. The high word is still less than D,
since the original high word was at most d−1
and the incoming bits are less than the scale.
Process each of the two remaining digits t with
partial remainder R. For N = RB+t the quotient
digit k = floor(N/D) is below B. Estimate it by
e = min(B−1, floor(R/v)). From kvB ≤ N we
have k ≤ e. Also eD−N ≤ ew < B² ≤ 2D.
Thus k ≥ e−2.

Compute N−eD as (R−ev)B+t−ew. If R−ev is
at least B then the result is nonnegative,
otherwise comparison of the last two terms
detects a negative result. Subtract modulo B².
When negative, add D once. An unsigned carry
means the exact result has crossed zero.
Without a carry add D once more. The initial
deficit was less than B² and e−k ≤ 2, so the
second addition must cross zero. Each restored
remainder is below D. Shift the final one back down.

To round, compare the remainder to its complement
in the divisor. A step away from zero increases
the quotient magnitude by one and flips the
residual sign while replacing the magnitude with
its complement. Check the original quotient against
the signed limit less the increment. Even with
the minimum signed divisor, every remainder
magnitude fits in the positive signed range.

For UInt128 operands the same call returns
`(UInt128, UnsignedResidual)`. A rounded-up
quotient has a negative residual whose magnitude
can exceed Int128.max. Zero is nonnegative.
`wrapped()` gives the residual modulo 2^128.
Reject the quotient step if it would increment
UInt128.max. The same bounds and ownership apply.
