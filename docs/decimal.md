# Finite decimal conversion

For finite arithmetic and text with a stored base-ten scale, see
[Decimal64](decimal64.md).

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
   There is only one rounding and the result is always normal.
5. For remaining d ≤ 19 and |q| ≤ 27, perform step 3 in unsigned
   128-bit arithmetic. Here C < 10^19 < 2^64 and 5^27 < 2^63, so
   a < 2^127 and b < 2^63. Obtain s = floor(log₂(a/b)) by one aligned
   comparison after counting leading zeros. Adjust a or b by a power
   of two until the ratio lies in [2^52, 2^53). Shifting a left gives
   a < b × 2^53 < 2^116. Shifting b left gives b ≤ a/2^52 < 2^75.
   Take one integer quotient and compare twice the remainder with
   the denominator, incrementing on a tie only for an odd quotient.
   All results are normal. Add (s+q+1022) × 2^52 to the rounded
   significand to incorporate its leading bit and any carry.
   Longer coefficients and wider exponents retain the general path.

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

The C13 measurements below predate the 128-bit path. For a direct
before and after comparison on 17-digit fields, see
[Wave 23](f-series/review-wave23.md).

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

## C14 · Shortest round trips

`format_decimal(x)` returns owned ASCII. Zero produces `0` or `-0`,
preserving its sign. Infinity and NaN raise `DecimalError.nonfinite()`.
For other values minimize the number of significant decimal digits
needed for nearest-even binary64 round trip. Choose the closest such
decimal, breaking an exact tie with the even decimal coefficient.
For coefficient c and power p (no trailing coefficient zeros),
choose the shorter of plain notation with an integer part and
`c` followed by `e` and p without redundant signs or zeros.
Prefer plain on equal lengths. For example, 100 stays `100`,
1,000 becomes `1e3`, and 1.23 × 10³⁰ becomes `123e28`.
The spelling is independent of locale. Only the significant digits
have a general minimality guarantee.

### The interval and digit bound

Decode the positive magnitude as m × 2^e. In units of 2^(e−2),
the exact value is 4m. The upper rounding margin is 2. The lower
margin is also 2 except at an exact power of two above the minimum
normal, where the preceding spacing is half as large and the margin
is 1. Endpoints are included precisely for even m. These rules also
cover the smallest subnormal and largest finite magnitude.

Choose a decimal grid using an integer estimate of the binary order
times log₁₀2. Multiply numerator, denominator and both margins by
the appropriate exact powers of two and five. Correct the estimate
in either direction until 1 ≤ numerator/denominator < 10. Remove a
digit by at most nine subtractions. The remainder and its complement
are the exact distances to the two closest grid points in denominator
units. A candidate is admissible exactly when that distance is inside
the respective margin, observing endpoint parity. If neither candidate
works, more distant points on this grid cannot work. Multiply the
remainder and both margins by ten for the next digit. The first
successful grid gives minimum precision. Either side may carry into
a neighboring decade. Strip trailing zeros after the final choice.

Seventeen digits suffice. The nearest point then has relative error
at most 5 × 10⁻¹⁷, less than 2⁻⁵⁴, a lower bound on the smaller
relative half spacing for any positive finite magnitude. The quotient
and a possible carry fit a signed 64-bit integer. The integer estimate
uses 78913/262144 and lies between −325 and 309 for all binary orders.
Even independently bounding the shifts by 1,385 bits, the powers of
five by 755 bits, the initial numerator by 55 bits and 18 decimal
scalings by 60 bits leaves room in 3,072 bits. Each fixed word array
uses 384 bytes. Numerator, denominator, margins, a normalization
bound and a distance fit six such arrays, plus lengths and scalars.
The 24-byte local output array covers one sign, 17 digits and an
exponent of at most five bytes. Plain notation is selected only when
it fits this bound. Work and scratch are O(1) for binary64.

The short path removes common factors of two first. Exact integers
below 2^53 have half spacing at most 1/2, so no other integer can
give a shorter decimal within the interval. For nonintegral values,
multiplying by five for each remaining denominator bit gives an
exact decimal. Keep this shortcut only if the coefficient fits 15
digits. A change of one last digit would incur relative error greater
than 10⁻¹⁵, outside the interval for these normal inputs. The general
algorithm handles the rest.

### Formatting verification

For each of 16,983 decimal grid values (c = 1…999, p = −8…8), use
a table of text candidates at p = −10…10, keyed by pinned `atof`
bits and visited in increasing coefficient length. This includes
every shorter possibility for the tested orders. Compare minimum
significant digit counts and reparse. Check 28,658 bit patterns from
both signs of exponent boundaries and neighbors, finite extremes
and seeded words, plus 650 signed exact dyadics. Compare against
the full interval calculation, require exact bits via C13 and
`atof`, and check the digits and round trip of pinned `String(x)`
from `std/builtin/_format_float.mojo`. Test nonfinite rejection and
both signed zeros. See the [external procedure](references.md#c14--shortest-decimals).

### Formatting measurements

Reuse 16 or 1,024 binary64 values per distribution. The
[driver](../benchmarks/decimal.mojo) checks full output against
the interval path and parses all results back to bits before timing.
Time 1,024 conversions per sample, including creation and release of
the output string. Keep its bytes observable and accumulate a count
plus the number of minus signs at the start. This is a consumption
check only. [Boost](references.md#c14--shortest-decimals) includes
notation conversion. Pinned String uses different notation, so the
comparison there is for round-trip formatting only.

Use [the CPU and build protocol](horizon.md#verification-method).
The ten workload checksums matched for all four paths. Median ns (MAD)
on the 1,024-value batches over seven samples after two warmups.

| Distribution | Host | Interval | Selected | Stdlib String | Boost with adapter |
|---|---|---:|---:|---:|---:|
| Integers | Intel | 491 (1.7) | 141 (0.18) | 221 (0.97) | 144 (0.13) |
| Integers | AMD | 198 (0.67) | 38.5 (0.078) | 104 (0.03) | 64.9 (0.31) |
| Sixteenths | Intel | 623 (3.4) | 186 (0.18) | 272 (1.1) | 166 (1.1) |
| Sixteenths | AMD | 245 (0.51) | 45.6 (0.069) | 128 (0.069) | 80.2 (0.15) |
| Subnormals | Intel | 4,684 (34) | 4,601 (7) | 513 (11) | 201 (2.9) |
| Subnormals | AMD | 1,985 (2) | 2,000 (1.3) | 220 (0.39) | 106 (0.088) |
| Mixed bits | Intel | 2,939 (81) | 2,853 (3.4) | 537 (11) | 210 (2.2) |
| Mixed bits | AMD | 1,154 (2.3) | 1,152 (1.4) | 227 (0.47) | 116 (0.24) |

The shortcut helps exact small quantities but can add a little work
when falling back. Long division and repeated scaling make general
formatting substantially slower than pinned String and Boost.
