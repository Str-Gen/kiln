# E233–E236 · Compressed vectors

[API and bounds](../sparse-vector.md) · [uBLAS panel](../references.md#boostublas-compressed-vectors) · [Driver](../../benchmarks/sparse_vector.mojo)

## Evidence

The comparison uses small integral weights so every mathematical
product and sum is representable. All 1,024 trials per operation agreed
with uBLAS on AMD. Assembly, scaled sum and outer product compared
35,840, 43,626 and 228,414 fields respectively. The two inner products
per trial also agreed across all four widths and both rounding modes.
The support comparison filters explicit zeros in the Boost result.

Independent tests use a dictionary with sorted keys, a one-row CSR
matrix, dense arrays, FMA residuals and exact rational products.
They cover misaligned starts, every tail through 33 common entries,
arbitrary exponents, subnormal ties, cancellation after overflow and
the last valid index at dimension Int.max. Compiler probes reject
writing the index span, reading a span after replacing its owner and
requesting width three. Both Linux x86-64 hosts ran the four new
runners (16 cases) and examples from source and package. AMD also
ran generic x86-64 builds and AddressSanitizer. All eight clients
compiled to AArch64 Linux objects. Arm execution remains unverified.

## Reproduction

Run `pixi run --locked mojo build -j 4 -O3 --fp-mode contract=off -I src
benchmarks/sparse_vector.mojo -o build/vectors`. Pin one process at
a time to CPU 3 with `taskset -c 3`. Both Linux hosts used Pixi 0.85.0
and Mojo 1.3.0 (421b1046) targeting the host. The AMD Threadripper PRO
9955WX has AVX-512. CPU 3 on the Intel Core Ultra 7 255H is a performance
core with AVX2. Build the [external adapter](../references.md#boostublas-compressed-vectors)
with GCC 13.3 on AMD and 16.2 on Intel, C++17, `-O3 -march=native
-ffp-contract=off -DNDEBUG`. Use preallocated uBLAS storage and
`push_back` for sorted assembly. Materialize the merge and row-major
outer expressions with room for 2n and 7n pairs respectively.

Use n = 7, 33, 257, 4,099 and 65,537 stored entries and dimension 2n.
There is no random seed. For i from 0 through n−1 place 1+(i mod 7) at
2i+1 in a. Place 1+(i mod 11) at the same positions in b and at
2i+[i divisible by 3] in c. Build a from sorted pairs. Separately time
2a+c, the outer product of a with a 17-vector storing j+1 at 2j for
0 ≤ j < 7, and the dot products with b (matching) and c (mixed).
Inputs are prepared before timing. Include result allocation and disposal.
Consume results and compare checksums of the nonzero count plus a
sampled value, or the whole scalar dot. All checksums agreed across
5,040 timed batches. The Boost expressions perform ordered arithmetic.
Kiln additionally validates inputs and detects numerical overflow.

## Measurements

Median nanoseconds per call (median absolute deviation) at n = 4,099.
Each of three processes performs two warmup batches and seven timed
batches per configuration. Batch size is max(1, ⌊B/n⌋) with B equal
to 16,384 for assembly and merge, 4,096 for outer and 65,536 for dot.

| Operation | AMD Kiln | AMD Boost | Intel Kiln | Intel Boost |
|---|---:|---:|---:|---:|
| Build | 5,388 (6) | 2,567 (14) | 7,451 (360) | 4,342 (10) |
| Merge | 9,821 (143) | 13,711 (150) | 13,466 (1,203) | 18,205 (235) |
| Outer | 27,542 (571) | 279,271 (3,034) | 32,730 (678) | 390,572 (4,125) |
| Matching, ordered width 1 | 2,286 (52) | 1,783 (0.1) | 2,456 (24) | 2,158 (2) |
| Matching, ordered width 4 | 1,528 (1) | | 1,627 (1) | |
| Mixed, ordered width 1 | 3,550 (2) | 2,032 (0) | 2,719 (4) | 1,632 (9) |
| Mixed, ordered width 4 | 3,556 (347) | | 3,559 (269) | |
| Matching, exact width 1 | 25,538 (28) | | 27,189 (74) | |
| Matching, exact width 4 | 29,187 (35) | | 55,679 (54) | |

Width four helps long ordered matching runs. At n = 7 the corresponding
width 1 and 4 medians are 6.28 and 5.13 ns on AMD, 11.42 and 11.74 ns
on Intel. The mixed and exact cases show the cost of checking blocks
and extracting lanes. Keep width one as the portable default. Use
ordered mode only when its rounding contract is appropriate.

Whole-driver Mojo builds took 1.72 s on AMD and 2.26 s on Intel,
with 69,356 and 70,571 text bytes. These are single compile observations.
Peak process RSS during timed native runs reached 26,880 and 35,936 KiB.
A separate Intel GDB trace counted calls to
`KGEN_CompilerRT_AlignedAlloc` for n = 17. Each ordered build requested
two 136-byte lists. The merge grew each list through six allocations
of 8 through 256 bytes. All eight dot variants together allocated
nothing. Outer with two length-34 operands and 17 entries apiece
requested 280 offset bytes and two 2,312-byte arrays. This trace
excludes runtime allocations outside the Mojo list allocator.
