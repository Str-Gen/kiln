# E305–E308 · Custom dimensions

[Contracts and proofs](../custom-dimensions.md) · [Boost.Units panels](../references.md#boostunits-custom-dimensions) · [Driver](../../benchmarks/exact_unit.mojo)

## Evidence

Dimension bases and algebra agreed on 516 and 360 fields.
The scale checks covered 81,925 ordinary conversions, 65,544
extreme cases and 196,617 integral results. Mixed quantities
matched 114,695 Boost.Units records and 106,509 high-precision
records. The [reference notes](../references.md#boostunits-custom-dimensions)
record two adapter corrections for zero powers and an
unreduced zero quotient. Native tests verify cancellation
using BigRational, exact dimensions, signed minima and
rejected borrows. Compiler probes also check type-only
expressions, incompatible dimensions, invalid widths and
unrepresentable result scales.

The optimized validation maps all admissible counts to one
unsigned interval. Check it independently using signed 128-bit
products and remainders at width eight. Put the candidate
at index i mod 17 in an otherwise zero array. Check every
output position on failure and the scaled value on success.
For each ratio reset the [generator](../references.md#boostdecimal-special-values)
to 20261230 and advance once per trial. Use all signed 16-bit
integers in order, then 65,536 signed generator words. When
bit 1 of a generated input is set, round down to a multiple of
the denominator if that fits. Let M = 2⁶³−1. Use 1, 1/2,
1/2⁶², 1/(M−1), 1/M, 1/14400, 14400, 2500/1001, 7/12,
5/24, 19/23, 2/3, 3/2, M/(M−1), (M−1)/M and M.
All 2,097,152 outcomes agreed, including 738,395 successes,
232,458 overflows and 1,126,299 fractional results.

At `661d427` AMD passed 3,431 cases, three standalone runners,
774 examples and eight package consumers. Intel passed the
four focused source runners and examples across the component
commits. All eight final package consumers passed on Intel.
The four runners contain 22 cases. On AMD all clients passed
generic x86-64 and AddressSanitizer and produced AArch64 Linux
objects. Arm execution remains unverified.

## Reproduction

Use the [wave 59 hosts and flags](review-wave59.md#reproduction)
with `benchmarks/exact_unit.mojo` and the [pinned units and
ratios](../references.md#boostunits-custom-dimensions). Pin
each process to CPU 3. Run three pairs, C++ first only in
pair two. Each process runs two warmups and seven timed
batches per configuration. Report median ± median absolute
deviation over 21 batches in **nanoseconds per complete pass**.
All 2,688 sample checksums agreed within matching groups.

For integral counts, use the three E307 generators in the
reference notes, resetting each array and using sizes 19,
4,099 and 131,075. Expand gross to centi, convert fractional
block units to dozens or reduce centi to gross. Use spans
starting at offset one and reuse output storage. Time
max(1, floor(262144/n)) passes per batch. Retain the output
and sum the value at (997i mod n) for each pass i starting
at zero. Verify the three scale ratios once with
`boost::units::conversion_factor`. Boost has no matching atomic
batch operation. The C++ column times a specialized adapter
using those constants, first validating unsigned divisibility
and signed limits, then writing signed results in a second
loop. Only successful batches are compared.

| Operation and n | AMD w1 | AMD w4 | AMD w8 | AMD w16 | AMD C++ | Intel w1 | Intel w4 | Intel w8 | Intel w16 | Intel C++ |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Fraction 19 | 10.03 ± 0.01 | 4.76 ± 0.08 | 4.56 ± 0.01 | 4.24 ± 0.00 | 22.03 ± 0.02 | 8.68 ± 0.00 | 7.06 ± 0.04 | 5.66 ± 0.02 | 5.67 ± 0.00 | 21.53 ± 0.02 |
| Fraction 4099 | 2072 ± 4 | 778 ± 2 | 468 ± 2 | 436 ± 3 | 4659 ± 7 | 1501 ± 5 | 1335 ± 51 | 1637 ± 3 | 1446 ± 1 | 4493 ± 7 |
| Fraction 131075 | 66521 ± 71 | 28673 ± 140 | 21983 ± 100 | 21322 ± 71 | 465813 ± 1402 | 53092 ± 853 | 46868 ± 717 | 73289 ± 185 | 56283 ± 101 | 444717 ± 1280 |
| Expand 131075 | 57827 ± 140 | 26500 ± 220 | 20952 ± 119 | 20672 ± 181 | 38648 ± 70 | 48863 ± 224 | 37686 ± 51 | 68779 ± 423 | 45776 ± 186 | 55110 ± 2069 |
| Reduce 131075 | 79731 ± 220 | 29184 ± 81 | 22164 ± 100 | 22244 ± 141 | 420965 ± 2414 | 58592 ± 932 | 52388 ± 102 | 62794 ± 127 | 54850 ± 161 | 749407 ± 3917 |

Compared with the two divisions in `6eeaa8c`, fractional
conversion at n = 131,075 went from 46,029 to 21,983 ns at
width eight on AMD and from 123,753 to 46,868 ns at width
four on Intel. The two hosts favor different widths. Intel
expansion at width eight regressed from 48,441 to 68,779 ns.
Use the four-lane result as a starting point on this AVX2 host.

For scalar operations use the first 4,099 E308 pairs and
four passes per batch. Measure construction of a reduced
fraction from the first numerator and second denominator,
block to dozen conversion, gross versus dozen less-than,
their sum in dozens and gross times ticks. Convert gross to
dozen in Boost for comparison and addition. Sum the Booleans
or numerators plus three times the denominators. These cases
fit the reference storage. Kiln checks representability and
can fall back to wide intermediates for mixed addition.

| Operation | AMD Kiln | AMD Boost | Intel Kiln | Intel Boost |
|---|---:|---:|---:|---:|
| Construct | 35879 ± 313 | 24452 ± 115 | 78022 ± 337 | 58576 ± 295 |
| Convert | 52417 ± 110 | 51808 ± 70 | 142738 ± 534 | 128756 ± 1666 |
| Compare | 14905 ± 8 | 26628 ± 20 | 18818 ± 66 | 77997 ± 1394 |
| Add | 84127 ± 7208 | 59662 ± 300 | 184834 ± 733 | 131381 ± 466 |
| Multiply | 67324 ± 345 | 47459 ± 110 | 159607 ± 779 | 131593 ± 626 |

Comparing directly by cross products avoided a rational
conversion. Boost was faster on the other four scalar
workloads at these medians.

## Memory and builds

Units occupy zero bytes and quantities occupy 16 bytes.
On both hosts a breakpoint on `KGEN_CompilerRT_AlignedAlloc`
saw no calls for ordinary operations, a wide cancellation
or 1,027 stack-backed inputs at each width and ratio above.
The Intel C++ process made 48 heap allocations including
vector setup and runtime overhead. Single builds with every
width follow. Baseline native text sizes were 67,692 bytes
on AMD and 71,505 on Intel.

| Build | Compile s | Compiler peak KiB | Text bytes | Max process KiB |
|---|---:|---:|---:|---:|
| AMD Kiln | 1.75 | 398340 | 63749 | 12800 |
| AMD Boost | 0.64 | 176052 | 30101 | 11520 |
| Intel Kiln | 2.46 | 412252 | 68178 | 19304 |
| Intel Boost | 0.90 | 217424 | 28731 | 13564 |
