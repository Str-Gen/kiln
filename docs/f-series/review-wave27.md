# F105–F108 · Durations and civil time

[Contract](../civil-time.md) · [Boost setup](../references.md#boostchrono-and-boostdatetime) · [Driver](../../benchmarks/civil_time.mojo)

## Exact conversion

For input count x and periods a/b and c/d, reduce the ratio
A/B = ad/bc at compile time. Each product fits in 126 unsigned
bits. Use a single word when possible and a two-word product when
A fits a word. When A needs more space, split off its integer
quotient. A whole part larger than 2⁶³ overflows for every nonzero
magnitude. Otherwise the integer contribution fits in 127 bits.

For the remainder F = A mod B, maintain prefix times F = qB + r.
Each bit doubles the prefix and adds zero or one. Double r and
conditionally add F. Since the new residue is below 3B it fits
in 128 bits and needs at most two subtractions. This gives
the quotient of a product up to 189 bits without storing it.
Combine the integer and fractional quotients and then round once.
Test the signed magnitude before applying the sign, including
the extra representable unit at the negative endpoint.

The existing floating-point rounding policies also implement the
exact remainder interface. Native checks compare to `std.math`
for small inputs and cover half ties, cancellation, custom rounding,
the full signed range and overflow caused only by rounding.
Separate compilation rejected three invalid periods, mixed units
in a comparison and a missing rounding policy.

## Calendar arithmetic

A time shift splits the signed adjustment by Euclidean division
before adding its remainder. The sum is below two days. The two
signed civil limits differ by less than 2⁵⁹ microseconds. Testing
the adjustment against the distance to each endpoint prevents
overflow even at `Int.min`. The epoch count is the entire timestamp.
Date extraction divides by the positive day length and reuses the
existing validated Gregorian serial conversion.

The pinned `std.time` provides clock reads, sleep and timing.
The calendar and exact period arithmetic have no direct counterpart
there. Native checks include all seconds in a day, a 146,097-day
cycle, leap days, epoch neighbors, both limits, all precision
settings, truncated and malformed inputs and byte positions.
Both ISO formats share a bounded parser and writer.

## Measurements

On one pinned AMD Threadripper PRO 9955WX logical CPU, use
Mojo 1.3.0 (`421b1046`) release defaults and g++ 13.3 C++20 with
`-O3 -march=x86-64-v3 -ffp-contract=off -DNDEBUG`. Use two
warmups and seven samples in each of three processes, repeating
max(2,16384//n) times. All 945 checksums matched at n = 7, 257
and 4,099. Times are median ± MAD in ns for 4,099 rows.

| Work | Initial | Final | Boost |
|---|---:|---:|---:|
| Round ticks to microseconds | 11,851 ± 3 | 6,063 ± 3 | 3,455 ± 3 |
| Extract time, shift and carry | 6,002 ± 3 | 9,588 ± 17 | 5,612 ± 13 |
| Shift timestamp and read epoch | 62,110 ± 30 | 1,853 ± 6 | 2,781 ± 7 |
| Parse and read epoch | 68,363 ± 67 | 68,046 ± 123 | 867,208 ± 3,388 |
| Allocate and write extended text | 693,566 ± 1,118 | 737,873 ± 484 | 984,491 ± 2,313 |

The initial implementation always used at least 128-bit arithmetic
for nonidentity conversion and stored a date and a time separately.
The final one-word timestamp benefits shifts and epoch queries.
Extracting fields and formatting now cost more. The text parsers
also differ in accepted grammar. The final executable text measured
52,877 bytes. A scalar API keeps checked failures local to one value.

## Integration

Eight focused tasks took 4.3 seconds on four workers. Eight separate
package clients took 3.8 seconds on five. Formatting left 1,367
files unchanged. The package measured 5,151,274 bytes. The lock
stayed unchanged.

All 806 tasks passed in 304.3 seconds on seven workers. The
404 runners covered 1,936 reported tests and three standalone
checks, alongside 402 examples. All twelve focused cases passed
on generic x86-64. The eight clients and driver compiled for
generic Linux AArch64. Intel and Arm execution are pending.
The documentation check followed 650 relative links.
