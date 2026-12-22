# Finite decimal conversion

Run `pixi run --offline --locked test-decimal` and
`pixi run --offline --locked example-decimal`. The
[public example](../examples/decimal.mojo) reads a numeric field without
copying or decoding a whole record. All indexing is in bytes. Use the
default binary64 rounding mode (nearest, ties to even), with ordinary
IEEE division and no reassociation.

## C13 · Parse a prefix

`parse_decimal(bytes)` returns a Float64 and the length of the longest
valid prefix. A leading minus is optional. Read digits, optionally
including one decimal point, with at least one digit total. A trailing
point is allowed. Include a subsequent `e` or `E`, optional sign and
digits only when there is at least one exponent digit. Thus `12e+`
returns (12, 2). A space, leading plus, infinity or NaN cannot start
a number. No special treatment of NUL, separators, hex or underscores.
To require a complete number, check the consumed length too.

Empty input or failure to begin a mantissa raises
`DecimalError.invalid_syntax()`. Exact zero keeps its sign, including
with extreme exponents. A nonzero value rounding to zero or infinity
raises `DecimalError.out_of_range(consumed)` with the full prefix
length. This distinguishes valid subnormals, truncation of an
exponent, and an unrepresentable result. No input mutation, retained
view, partial result or allocation. The fixed binary64 algorithm uses
O(1) space and O(n+1) worst-case work on n bytes. Even a tail after
thousands of digits may determine rounding or the returned end.

### Rounding argument

1. Count digits before the point and initial zeros separately. For
   nonzero input their difference minus one plus the explicit exponent
   is the decimal order h. Accumulate exponent magnitude in 128 bits.
   Once it reaches Int.max + 4096, even the largest input cannot cancel
   it into range. Further digits still advance the end. Reject orders
   outside [−324,308], where the magnitude must round to zero or
   infinity. A wide exponent also prevents overflow under cancellation.
2. Keep the first d ≤ 800 significant digits as an integer C and a
   flag for any nonzero discarded digit. The retained value is
   C × 10^q for q = h+1−d. No binary64 rounding boundary can lie
   strictly inside this truncation interval. Each boundary, including
   the zero and overflow boundaries, is k × 2^p with k < 2^54 and
   −1075 ≤ p ≤ 970. For negative p its exact decimal coefficient
   is at most 2^54 × 5^1075 < 10^768. For nonnegative p it is below
   2^1024. Thus a discarded tail matters only at equality with the
   lower endpoint, where it breaks a tie upward in magnitude.
3. Form a/b × 2^q by multiplying C or the denominator by 5^|q|.
   Align bit lengths and adjust by at most one bit to obtain
   1 ≤ a/b < 2 with binary exponent E. Below −1075 or above 1023
   the result is out of range. Otherwise extract min(53,E+1075)
   bits by binary long division. Each step subtracts b if needed
   and doubles the remainder, so 0 ≤ a < 2b remains true. With
   E = −1075 extract zero bits. Now compare twice the remainder
   with b. Round up beyond half or on an exact half with a nonzero
   discarded tail or odd retained quotient. Adding the exponent field
   to the rounded quotient propagates any carry, including across the
   smallest normal boundary. Reject zero and infinity, then attach sign.
4. A short path for d ≤ 16, C ≤ 2^53 and |q| ≤ 22 uses one floating
   multiply or divide. Both operands are exact since 5^22 < 2^53.
   There is only one rounding and the result is always normal. Other
   cases use the integer algorithm.

For the fixed scratch bound, a 19-digit prefix fits UInt64. Accumulate
later digits in groups of at most nine. Each natural holds 96 base-2^32
words. Before alignment, C < 10^800 and a negative q needs at most
5^1123 in the denominator. For q ≥ 0, C × 5^q ≤ C × 10^q < 10^309.
Each bound fits 2,658 bits. Alignment brings the smaller bit length
up to the larger. Normalization and doubled remainders require at
most one more bit. The 3,072 available bits suffice. Products with
one-word multipliers plus carry fit UInt64. Borrowed differences fit
signed 64-bit words. Stack scratch for the two word arrays is 768
bytes plus lengths and locals. The serial digit dependencies and
short bounded division loop favor a scalar baseline.

### Verification

The [native tests](../tests/test_decimal.mojo) build exact powers
2^−1074 through 2^1023 with decimal digit lists. For 98 adjacent
binary64 pairs construct the exact midpoint from its odd numerator
and power of two, plus decimal neighbors one tenth of the last place
away. Check all 294 outcomes including ties, subnormals, signed zero
boundaries and overflow. Require bit equality, with no numerical
tolerance. Also test malformed prefixes, incomplete exponents,
untrusted bytes, an 8,193-zero tail after an exact midpoint, and long
cancelling exponents. Compare with pinned `atof` on 4,096 generated
complete numbers and with both `atof` and the integer path on 470
short-path boundary cases. The pinned string parser accepts a
different grammar and consumes a whole StringSpan. See the separate
[Boost.Charconv trace](references.md#c13--decimal-parsing).

### Parsing measurements

The [driver](../benchmarks/decimal.mojo) tests 1, 6, 9, 15, 16, 19,
32, 128, 768 and 1,025 significant digits. Reuse 64 complete strings
per workload. Exponents are in [−5,5] for compact and [−270,270] for
wide. See [the fixture procedure](references.md#c13--decimal-parsing)
for the generator. Check all bits and consumed lengths before timing.
Use ⌊128/d⌋ batches of 64, clamping the batch count to 2…32. Consume the low 24 bits
of each result plus the end offset. All 20 workloads matched across
four methods. Use [the CPU and build protocol](horizon.md#verification-method).
Median ns per parse (MAD), seven samples after two warmups.

| Case | CPU | Digits | Always integer | Selected | Stdlib atof | Boost |
|---|---|---:|---:|---:|---:|---:|
| Compact | Intel | 6 | 222 (0.36) | 13.5 (0.21) | 18.4 (0.013) | 8 (0.01) |
| Compact | AMD | 6 | 157 (0.34) | 13.5 (0.015) | 17.8 (0.007) | 7.49 (0.007) |
| Wide | Intel | 19 | 521 (0.13) | 522 (1.4) | 43.3 (0.052) | 10.2 (0.021) |
| Wide | AMD | 19 | 572 (0.52) | 574 (0.94) | 37.7 (0.052) | 11.8 (0.023) |
| Compact | Intel | 768 | 7,027 (5.6) | 7,027 (8.8) | 1,108 (0.35) | 112 (0.12) |
| Compact | AMD | 768 | 6,906 (2.6) | 6,907 (7.2) | 918 (0.16) | 128 (0.16) |

Keep the short path. Exact division is relatively expensive on wide
exponents and long coefficients. The current tradeoff gives a compact
bounded proof and explicit prefix errors at that cost.
