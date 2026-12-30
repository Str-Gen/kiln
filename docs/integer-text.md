# Integer prefixes and caller-owned output

[Implementation](../src/datastructures/integer_text.mojo) ·
[Parse example](../examples/integer_parse.mojo) ·
[Format example](../examples/integer_format.mojo)

Use `parse_integer[DType.int32, 8](field, 16)` on bytes such as
`-7f0A;next` to obtain −32522 and the count 5. The semicolon remains for
the enclosing grammar. Use `format_integer[8, True](value, destination, 16)`
to write `-7F0A` into the first five positions of a mutable byte span.
No terminator is added. Both operations accept signed and unsigned 8-,
16-, 32-, 64- and 128-bit integers. The default radix is ten.
Pass the radix as an ordinary argument, from 2 through 36 inclusive.

## Reading

The function borrows the input only for the duration of the call and
returns an owned scalar and byte count. Accept 0–9 and A–Z or a–z
when their values are below the radix. Only a signed destination admits
an initial minus sign. No initial plus, whitespace, separators or
radix markers are recognized. Thus `0xff` in base 16 consumes just the
first zero. Trim whitespace explicitly with [trim_ascii](ascii-trim.md)
if appropriate. An empty field or a sign alone has no numeric prefix.

The first out-of-alphabet byte ends a successful number or a range
error. Count every digit even after overflow, including leading zeros.
A SIMD probe can inspect later bytes within the supplied span, always
returning the same consumed count as the scalar loop.

## Writing

The source is a scalar value. Its type is inferred. Emit the shortest
unsigned magnitude, preceded by a minus for a negative input. Zero emits
one digit. By default letters are lowercase. The second compile-time
argument selects uppercase. Validate radix and capacity before any write.
Only the prefix of the returned length is overwritten. No invalidation
or allocation occurs, and no borrow survives the call.

| IntegerTextError case | Meaning |
|---|---|
| `invalid_base()` | Radix outside 2 through 36, checked before syntax or capacity |
| `invalid_syntax()` | No complete first digit, including an invalid sign |
| `out_of_range(n)` | A syntactically valid n-byte prefix is outside the chosen type |
| `buffer_too_small(n)` | n bytes required including sign, destination unchanged even if empty |

## Invariants and work

Use the loop-invariant and radix arguments of CLRS, fourth edition,
chapters 2 and 8. In base b the prefix with numerical value v followed
by k valid digits of numerical value d has value vbᵏ+d. Accumulate an
unsigned magnitude with limit equal to the type maximum, plus one if
negative. Finish negative values by unsigned subtraction and narrowing.
This includes the signed minimum. Once a prefix is too large, no later
digit can bring it back into range. Counting therefore continues without
needing a wider and wider accumulator.

Width 1 selects the scalar path. Widths 8, 16 and 32 classify full byte
groups at once. Three pairwise stages combine digits into two-, four-
and eight-digit quantities in positional order, accounting for machine
byte order. The maxima 36²−1, 36⁴−1 and 36⁸−1 fit UInt16, UInt32 and
UInt64 respectively. Append the eight-digit groups in order.
For targets up to 64 bits, each append computes in UInt128 since even 2⁶⁴ × 36⁸ is below 2¹⁰⁶.
Remember overflow before narrowing. A block that includes a terminator
is retried with complete eights, then single bytes. Only complete groups
are loaded, using byte alignment. A 256-byte scalar table is generated
at compile time from the common ASCII mapping. The SIMD path can use
unsigned subtraction alone in bases through ten.

For output, determine the exact count before writing. The digit positions
are successive coefficients of the magnitude in base b. Repeated
division yields them from least to most significant. In a power-of-two
base, masked shifts recover independent positions. The last full block
may overlap a preceding one. Positions use shifts relative to the original
value, so both writes agree. The largest shift is the bit offset of the
most significant nonzero digit, at most 63. Short outputs fall back to
single-digit shifts. Decimal length is counted in blocks of eight, four,
two and one. For each block of eight output digits one remainder modulo
10⁸ gives eight positions to extract with constant divisors. Short decimal
tails use single digits.

At fixed SIMD width, parsing needs O(1 + number of consumed digits)
work and formatting O(output length). Both use O(1) scratch with no
dynamic allocation. A very long overflow still has linear cost because
the API supplies the end position. The
[parse tests](../tests/test_integer_parse.mojo) compare ordinary
whole numbers to stdlib `atol`. The [format tests](../tests/test_integer_format.mojo)
compare decimal strings and unprefixed `hex`. The separate
[model](../tests/integer_text_model.mojo) uses signed 128-bit repeated
division for all bases. See [Boost.Charconv](references.md#byte-text-panels)
and the [wave review](f-series/review-wave02.md) for the comparison domain.

## E297 · Signed 128-bit strings

Use `integer_string[16, True](reading, 16)` as in the
[signed example](../examples/signed_128_text.mojo) to return
an owned, uppercase hexadecimal string. The 128-bit scalar type
is inferred. The same runtime bases, digit cases and widths as
for [bounded writing](#writing) apply. The defaults are decimal,
lowercase and scalar. Invalid bases raise `IntegerTextError.invalid_base()`.
Zero yields one zero. The only possible sign is a minus. No
terminator or padding is part of the resulting string.

The pinned standard library in `std/builtin/format_int.mojo` and
`std/simd.mojo` already writes integral scalars. The public
`bin`, `oct`, `hex` and decimal `String` conversions overlap at
four bases. The [signed tests](../tests/test_signed_128_text.mojo)
compare these directly with prefixes disabled, then use
[BigInt](big-integer.md) for all 35 bases. Construct the model
from two unsigned words and subtract 2¹²⁸ for negative input.
Run `pixi run test-signed-128-text` and
`pixi run example-signed-128-text`.

Convert an Int128 to its magnitude by interpreting its bits as
unsigned and subtracting from zero for a negative input. This
works at −2¹²⁷. For each base b the compiler generates the largest
power p = bᵏ that fits in UInt64. Dividing by p extracts k low
digits. Use a shift for powers of two. Store the remainder, replace
the magnitude by its quotient and repeat until the quotient fits
in one word. Since p > (2⁶⁴−1)/36 > 2⁵⁸, at most two divisions
are needed. A value that fits immediately needs neither.

In bases 2, 4 and 16 use a full 64-bit low word, equivalent to
p = 2⁶⁴ and k = 64, 32 or 16. Extract the low bits and shift the
UInt128 right by 64 to avoid forming p in a UInt64. A group
shorter than the selected width can still use eight lanes when
at least eight positions remain.

The original magnitude is the leading word followed by the
saved groups in reverse extraction order, each weighted by the
corresponding power of p. Write the leader minimally. Give the
existing digit kernel exactly k output places for each saved
group, retaining any internal zeros. In power-of-two bases, the
largest shift in each such group is below 64. Use at most 129
bytes of local character storage, enough for a sign and 128 binary
digits. For d output bytes allow O(d) time and owned result space,
O(1) scratch and no retained borrows.

## E298 · Unsigned 128-bit strings

Pass a UInt128 to the same `integer_string` operation. The
[example](../examples/unsigned_128_text.mojo) renders a counter
with its highest bit set. Always interpret that bit as part of
the magnitude. Unsigned output needs at most 128 digits and
never begins with a sign. The result is independent of every
other call. The same group construction, work and space bounds,
case selection, invalid-base handling and standard conversions
apply. For nonnegative values below 2¹²⁷ the signed and unsigned
spellings are identical.

Run `pixi run test-unsigned-128-text` and
`pixi run example-unsigned-128-text`. The [tests](../tests/test_unsigned_128_text.mojo)
exercise both sides of 2⁶⁴ and 2¹²⁷, values near the maximum,
random words, and the neighbors of all representable powers of
each radix. Check the [Boost.Charconv comparison](references.md#boostcharconv-128-bit-integers)
for matching semantics.

## E299 · Wide integer prefixes

Use [`parse_integer[.uint128,16]`](../examples/parse_128.mojo) or
`parse_integer[.int128]` on a borrowed byte span. Return the owned
scalar and the number of bytes consumed. The [grammar](#reading),
widths, error precedence and linear scan bounds above also apply
to 128-bit targets. The pinned `atol` returns a machine Int and
parses whole fields. The [tests](../tests/test_parse_128.mojo)
compare valid whole fields in its range and check BigInt values
through the full 128-bit range.

Let M = 2¹²⁸−1. For a group of one or eight valid digits use
f = b or b⁸, and 0 ≤ d < f for the value of the group. The compiler
precomputes floor(M/f) for each group size and base. Appending d
to prefix v is out of range if any of these conditions holds.

1. v exceeds floor(M/f), so even vf exceeds M.
2. With the product in range, the wrapped sum vf+d is smaller
   than d. Exactly one carry out of the word occurred.
3. The in-range sum exceeds the sign-dependent magnitude limit.

Keep the overflow flag set for the rest of the prefix. This
remains correct even when subsequent arithmetic uses truncated
bits. A delimiter ends the reported byte count. Complete vector
groups can skip arithmetic after overflow. Use unsigned
subtraction for the signed minimum. The existing narrower types
still use a 64-bit accumulator with exact 128-bit intermediates.

Run `pixi run test-parse-128` and `pixi run example-parse-128`.
The [reference comparison](references.md#boostcharconv-128-bit-integers)
records a compiler-mode difference for signed overflow.

## E300 · Bounded wide output

Pass an Int128 or UInt128 to `format_integer` with the same
parameters, errors and borrowing rules as [writing](#writing).
The [record example](../examples/format_128.mojo) leaves the
next delimiter intact. The writer uses the same fixed-size word
groups as [signed formatting](#e297--signed-128-bit-strings).
Determine the required length from the sign, the number of
digits in the leading word and k times the number of low groups.
Validate radix and then the available byte count before writing
even the sign. Return the number of bytes written. Only the
successful prefix changes. No allocation, resizing, retained
borrow or invalidation occurs.

A capacity of 129 handles every signed word and radix, and 128
suffices for unsigned words. A signed decimal field needs at
most 40 positions. Time is O(d) for d output bytes with constant
scratch. Run `pixi run test-format-128` and
`pixi run example-format-128`. The [tests](../tests/test_format_128.mojo)
sweep capacities 0 through 131 for both extreme magnitudes, all
radices, widths and cases, including unaligned destinations,
checking every byte on success and failure.
