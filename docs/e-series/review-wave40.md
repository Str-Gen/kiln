# E157–E160 · Wide machine integers

[API](../integer-128.md) · [Comparison](../references.md#boostint128-arithmetic-and-bytes) · [Driver](../../benchmarks/integer_128.mojo)

## Fixed-width arithmetic

Mojo supplies signed and unsigned 128-bit lanes, integer operations,
bitcasts and `std.bit.byte_swap`. Signed addition overflows when both
operands have a different sign from the wrapped result. Subtraction
overflows when the operands differ in sign and the result differs
in sign from the left operand. Clamp to the appropriate endpoint.
Unsigned addition detects a carry and subtraction a borrow.

Scalar multiplication works on unsigned magnitudes. Use 2¹²⁷ as
the signed negative limit and one less as the positive limit.
If both upper halves are nonzero, the product is at least 2¹²⁸.
Otherwise subtract the low product from the limit, rejecting it
first if already too large. Only one cross term can remain. Compare
it to the remaining room shifted right by 64 before adding it.
For groups keep a compact per-lane check using limit divided by
the nonzero second magnitude.

Dividing magnitudes handles the signed minimum. The quotient
rule decides whether to increment the magnitude. Compare r with
|y|−r for nearest rounding. Incrementing reverses the residual
sign and replaces the magnitude with |y|−r. An increment cannot
overflow a valid quotient because a nonzero remainder requires
a divisor magnitude of at least two.

The exact identity x+y = 2(x AND y) + (x XOR y) also holds for
sign-extended words. Arithmetic right shift of the differing
bits therefore gives the floor midpoint after adding the
common bits. Increment only for an odd sum with x greater than y.

## Checks

Compare saturation and midpoint to exact big integers at the
extremes, across every power of two and around the last product
that fits. Check grouped results against single lanes. A separate
small signed model orders both neighboring multiples by distance
and applies the eleven tie and direction rules. The Boost.Int128
panel matched all 32,768 rows, including 720,643 quotient and
residual pairs. Word loads and stores agree with shifts and
native byte swapping. Include unaligned fields, guards,
incomplete tails, failed writes and checked record positions.
Two probes rejected a 64-bit field on a 128-bit word and a
64-bit argument to the 128-bit midpoint.

## Measurements

Use the [earlier configuration](review-wave37.md#measurements),
two warmup and seven measured batches across three processes.
Use 7, 65, 257 and 4,099 signed pairs from the comparison word
generator with the seed reset for each length. At i mod 3 equal
to zero shift both right by 65, at one shift the divisor by 56,
then set its low bit. Use nearest-even division. Sum low words
or the XOR of the quotient and remainder. Exercise four-field
in-place reversal separately. Boost uses byte arrays for each
field. Each batch repeats max(4,⌊32768/n⌋) times.

All 2,016 checksums agreed, including separate scalar Boost runs
for the four-lane comparisons. Median ± median absolute deviation
in ns per 4,099 items.

| Operation | Initial Kiln | Final Kiln | Boost |
|---|---:|---:|---:|
| Add | 2,361 ± 2 | 2,361 ± 4 | 2,063 ± 9 |
| Add, four lanes | 3,308 ± 6 | 3,043 ± 3 | 2,117 ± 26 |
| Multiply | 11,839 ± 9 | 7,936 ± 9 | 12,253 ± 20 |
| Multiply, four lanes | 11,789 ± 17 | 11,841 ± 14 | 12,259 ± 13 |
| Midpoint | 3,729 ± 4 | 3,853 ± 3 | 8,325 ± 6 |
| Midpoint, four lanes | 4,000 ± 3 | 4,073 ± 7 | 8,327 ± 11 |
| Rounded division | 16,629 ± 3 | 17,027 ± 4 | 14,741 ± 44 |
| Byte reversal | 874 ± 2 | 873 ± 2 | 10,480 ± 10 |

The half-word product improves scalar work, including seven items
at 14 ns against the original 21 ns. Applying the same branches
to four lanes took 13,206 ns on the large case. Retain the guarded
quotient check for grouped multiplication. The unchanged midpoint
and division timings show sensitivity to code layout. There is
no automatic switch to four-lane arithmetic. Executable text
measured 57,896 bytes.

## Integration

The eight focused tasks passed in 3.3 seconds on four workers.
The same clients passed against the precompiled package in 3.8
seconds on five workers. Formatting left 1,439 files unchanged,
the package occupied 5,502,952 bytes and the lock stayed unchanged.

All 846 tasks passed in 330.4 seconds with seven workers. The
424 runners reported 2,047 passing cases and three successful
standalone runners. All 422 examples passed. Generic x86-64 ran
the 13 focused tests successfully. The eight clients and benchmark
compiled for generic AArch64. Intel and Arm execution are pending.
