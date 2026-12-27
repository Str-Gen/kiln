# E165–E168 · Decimal quantities

[API](../decimal64.md) · [Comparison](../references.md#boostdecimal-finite-quantities) · [Driver](../../benchmarks/decimal64.mojo)

## One final rounding

The exponent refers to the least significant digit. To fit a
nonzero integer coefficient in 16 digits, discard the larger
of the excess digit count and the shortfall below exponent −398.
Apply both constraints in one division. On a tie use the parity
of the retained last digit. An additional nonzero discarded
suffix turns an apparent tie into a value above the midpoint.
A carry into digit 17 is exactly 10¹⁶, which rescales without
further rounding. A high exponent can be clamped to 369 by
multiplying the coefficient if the result still fits.

For addition align at the finer scale. A gap of at least 18
first allows all available trailing zeros on the coarser term.
If the remaining gap is still at least 18, the smaller term is
less than 0.01 unit. Even on the lower side of a power of ten
the nearest boundary lies 0.05 unit away. Otherwise exact
alignment needs at most 33 digits, within signed 128-bit storage.
For comparison a gap of 16 already decides magnitude for two
nonzero coefficients.

For text keep 17 significant digits and whether any later digit
was nonzero. A retained guard digit covers rounding beyond the
16th place or an earlier subnormal cutoff. Count places and the
explicit exponent separately so long runs of zeros can cancel.
Scan to the end even when an exponent cannot fit. A fixed
24-byte buffer covers the longest output, a negative plain
fraction with five zeros before its sixteen significant digits.

## Checks

The standard library provides string spans, signed integer
spelling and leading-zero counts. Check integer spelling directly.
Use exact `BigInt` alignment, quotient and remainder to validate
rounding independently. Include every exponent, the signed
machine limits, powers of ten, zero scales, exponent cancellation
after 12,000 digits, the smallest finite step, the overflow
boundary and every half-unit in a small signed range.

The 32,768-row Boost.Decimal panel matched all construction,
addition, subtraction, ordering, equality, rounding, reading
and writing comparisons. All requested exponents agreed after
successful quantization. An independent `cpp_int` model agreed
on exact terms including scales.

## Measurements

On a Threadripper PRO 9955WX pin one logical CPU. Use Mojo 1.3.0
(`421b1046`) with `--fp-mode contract=off` and g++ 13.3 in C++20
mode with `-O3 -march=x86-64-v3 -ffp-contract=off -DNDEBUG`. For
n in 7, 65, 257, 1,027 and 4,099, prepare c = (93073i + 101)
mod 2000001 − 1000000. Add c × 10⁻² to (131c + 51) × 10⁻⁴
or to c × 10⁻⁸⁹. Parse and write the two-place prices, and
round them to tenths. Retain the results and sum negative counts
or output byte lengths.

Use three processes per build, two warmup and seven measured
batches of max(2,⌊8192/n⌋) full traversals. All 1,575 checksums
matched. Times are median ± median absolute deviation in ns
at 4,099 prices.

| Operation | Initial Kiln | Final Kiln | Boost |
|---|---:|---:|---:|
| Add mixed scales | 100,051 ± 25 | 8,959 ± 15 | 18,939 ± 5 |
| Add with a large gap | 61,107 ± 70 | 9,109 ± 10 | 14,382 ± 6 |
| Read prices | 116,376 ± 200 | 55,038 ± 15 | 58,153 ± 101 |
| Write prices | 146,356 ± 180 | 60,902 ± 36 | 72,490 ± 126 |
| Round to tenths | 19,479 ± 5 | 9,840 ± 5 | 21,343 ± 25 |

The final calculation returns exact small results directly.
A table holds powers of ten. For larger results use the binary
exponent times 1233/4096 as a lower estimate of the common
logarithm, then correct with one power comparison. The error
is less than one for all intermediate magnitudes. Quantization
uses a single machine word. Formatting writes the completed
buffer once. The seven-price addition fell from 178 ns to
15 ns. Executable text measured 61,099 bytes. Individual values
use scalar integer arithmetic with data-dependent exponents.

## Integration

Eight focused tasks took 4.2 seconds on four workers. Eight package
clients took 4.1 seconds on five. Formatting left 1,460 files
unchanged. The package measured 5,534,259 bytes. The lock stayed
unchanged. All 862 tasks passed in 335.2 seconds on seven workers.
The 432 runners covered 2,070 reported cases and three standalone
checks, alongside 430 examples. Generic x86-64 passed the 12
focused tests. The eight clients and driver compiled for generic
Linux AArch64. Intel and Arm execution are pending.
Documentation checks followed 666 relative links.
