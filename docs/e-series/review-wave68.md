# E269–E272 · Checked floating destinations

[API and bounds](../float-conversion.md) · [Reference procedure](../references.md#boostnumericconversion-floating-destinations) · [Driver](../../benchmarks/float_conversion.mojo)

Floating conversions have independent questions of range and
precision. The default checks the finite range and rounds once.
Choose exact conversion to reject a fractional loss, saturation
to clip finite overflow, or inspect both conditions per lane.

## Evidence

All 22 native tests and four examples passed on Intel and AMD.
Both packages passed all eight clients. Generic x86-64 and
AddressSanitizer runs also passed. All eight AArch64 Linux
objects compiled on AMD. Arm execution remains unverified.
Five negative compilation probes rejected invalid types and widths.
The full locked AMD suite at `530cf7c` passed 3,250 cases, three
standalone checks, 738 examples and eight package clients.
The optimized revision at `6e9a4f2` passed the same coverage with
3,251 cases after adding the midpoint test.

The [reference panels](../references.md#boostnumericconversion-floating-destinations)
compare integer and floating inputs to both Boost.NumericConversion
and an independent Multiprecision model where applicable. Repeating
the 585 dtype, policy and width combinations after specialization
gave the same masks and first errors. A native test also compares
253,944 binary64 lanes covering every interval between adjacent
nonnegative finite half values. Each group includes both signs of
the midpoint and its immediate neighbors, plus two endpoints.

## Reproduction

Use the [wave 59 hosts and flags](review-wave59.md#reproduction)
with `benchmarks/float_conversion.mojo` at `6e9a4f2`. For each of
7, 257, 4,099 and 65,539 elements start at u = 20261230 and use
the [tail recurrence](../references.md#boostaccumulators-weighted-tails).
Generate n+1 words, skipping the first storage element to offset
each input span. Use signed high words for Int32 and signed full
words for Int64. Multiply high words by 10⁻⁵ for doubles. For exact
input use the high word modulo 12,345 divided by 32. For mixed
input use 10¹⁰⁰ every eighth word. Alternatively replace a single
double by 10¹⁰⁰ at the first, middle or last position.

Time an owned output including disposal, except for classification
which counts inexact or invalid inputs and positive overflows.
Catch and consume the first failing index for the three rejection
tests. For success retain the output and sum tags of the first,
middle and last results with weights 1, 3 and 11. A tag XORs the
two halves of the widened binary64 bits. For Boost, pass each
supported scalar through `numeric_cast`, filling a new zeroed
`std::vector` and catching positive overflow at the expected index.
These input panels exclude NaN and infinity. No directly equivalent
Boost half conversion, exact or saturating policy or mask API was
identified.

Use CPU 3, max(4, floor(32768/n)) repetitions per batch, two
warmup batches and seven measured batches, three processes per
implementation, reversing order for the middle pair. All applicable
checksums agreed across 9,408 measured batches on the two hosts.

## Results

Median ns per 65,539-element call ± median absolute deviation.
Widths 1, 2, 4, 8 and 16 were measured. Width one supplies the
scalar baseline. A dash denotes an unmatched operation.

| Operation | AMD 1 | AMD 8 | AMD Boost | Intel 1 | Intel 8 | Intel Boost |
|---|---:|---:|---:|---:|---:|---:|
| Int32 → single | 12271 ± 13 | 3185 ± 25 | 3485 ± 15 | 9886 ± 64 | 3877 ± 69 | 9543 ± 106 |
| Int64 → double | 12626 ± 102 | 5701 ± 83 | 8100 ± 68 | 11321 ± 35 | 9605 ± 24 | 19931 ± 350 |
| Double → single | 36678 ± 83 | 13373 ± 145 | 29560 ± 10 | 36601 ± 80 | 18626 ± 82 | 28324 ± 161 |
| Double → half | 389195 ± 120 | 18526 ± 125 | — | 208227 ± 308 | 20583 ± 240 | — |
| Exact single | 55724 ± 126 | 18055 ± 55 | — | 62569 ± 304 | 23452 ± 92 | — |
| Saturating single | 32709 ± 53 | 13711 ± 30 | — | 32582 ± 167 | 25770 ± 132 | — |
| Classify | 105179 ± 115 | 15160 ± 10 | — | 90316 ± 54 | 18108 ± 15 | — |
| First error | 7.50 ± 0.00 | 7.50 ± 0.00 | 1725 ± 5 | 6.50 ± 1.50 | 9.50 ± 0.50 | 3091 ± 56 |
| Middle error | 18998 ± 25 | 7396 ± 100 | 15929 ± 5 | 18939 ± 244 | 10002 ± 74 | 15908 ± 213 |
| Last error | 36901 ± 43 | 13373 ± 105 | 30146 ± 12 | 36706 ± 107 | 18758 ± 133 | 29942 ± 306 |

The original width-eight half path at `530cf7c` called a scalar
conversion helper for each lane. Its medians were 357 µs on AMD
and 258 µs on Intel. The sticky-bit intermediate reduced both to
about 20 µs. At 257 inputs the new width-eight medians were 91 ns
on both hosts against 1,536 and 828 ns at width one. Seven values
fall back to the scalar loop and took 53 and 44 ns. Results depend
on the target and type. Even at the largest size the Intel
Int64-to-double improvement over width one was small.

## Memory and compilation

Trace `KGEN_CompilerRT_AlignedAlloc` with non-inlined wrappers in
an optimized build on a 65,539-element span of doubles set to 0.1.
At width eight both hosts requested exactly one result allocation
of 262,156 bytes for single or 131,078 bytes for half. A group
classification and an overflow in the first position allocated
nothing. At `530cf7c` the latter allocated the entire result.
Later errors still dispose of a partly filled buffer. Intel
heaptrack recorded 390,479 allocations for the entire C++ driver,
including setup, warmup and exceptions.

| Build | Compile s | Compiler peak KiB | Text bytes | Max process KiB |
|---|---:|---:|---:|---:|
| AMD Kiln | 2.01 | 391320 | 93814 | 14848 |
| AMD Boost | 0.39 | 138820 | 15439 | 12032 |
| Intel Kiln | 3.06 | 410208 | 98856 | 21484 |
| Intel Boost | 0.44 | 175876 | 13285 | 13624 |

These are complete drivers with different operation counts. Kiln
also instantiates five widths. The totals do not isolate the cost
of a single conversion.
