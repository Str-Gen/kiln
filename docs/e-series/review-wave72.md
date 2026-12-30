# E285–E288 · Mixed partial derivatives

[API, invariants and cost](../mixed-jet.md) · [Boost.Math panels](../references.md#boostmath-mixed-partials) · [Driver](../../benchmarks/mixed_jet.mojo)

## Evidence

A second-order jet stores each mixed pair once. Test the actual
derivatives of dyadic polynomials, quotients, elementary functions
and a user-defined rule. Restriction to one direction agrees with
the second Taylor coefficient multiplied by two. Require independent
lanes, error order by point across batch tails, and both copies of
each off-diagonal entry in an extracted matrix.

The Boost.Math panels compared 696,476 fields on AMD. All 303,260
dyadic fields matched exactly. All 393,216 others met the stated
error budget. Compile probes rejected zero and 17 coordinates,
unsupported widths and an incomplete composition rule.

At `09da6b0` the complete AMD suite passed 3,326 cases, three
standalone checks, 754 examples and eight package consumers. At
`7d4b177` both hosts passed the new failure-order regression.
All four runners and examples passed from both packages. The
complete AMD run passed 3,327 cases, three standalone checks,
754 examples and eight package consumers.
AMD ran generic x86-64 and AddressSanitizer builds of the eight
clients and compiled them to AArch64 Linux objects. Arm execution
remains unverified.

## Reproduction

Use the [wave 59 hosts and flags](review-wave59.md#reproduction)
with `benchmarks/mixed_jet.mojo` at `7d4b177`. Time the two drivers
separately on CPU 3 in three process pairs, reversing program order
for the middle pair. Each process runs two warmup and seven measured
batches. Report median ± median absolute deviation in ns per call
over 21 samples. All 2,520 measured checksums agreed.

For three coordinates, seed x = (iteration mod 32)/32, y = 1.25,
z = −0.5. Separately time xy, x/y, exp(f) and matrix extraction
with prebuilt jets at x = 0.75. Here f = x²y+y²z+xz+z³. Use
8,192 iterations for seeds and matrix extraction and 4,096 for
each arithmetic operation. Keep the result and sample the value
and two partials or the weighted seed or matrix sum. Use
`make_ftuple<double,2,2,2>` and promote to full nested variables
before timing arithmetic in the external driver. Materialize the
matrix by calling six distinct derivative indices and mirroring.

| Operation | AMD Kiln | AMD Boost | Intel Kiln | Intel Boost |
|---|---:|---:|---:|---:|
| Three seeds | 6.30 ± 0.01 | 1.04 ± 0.00 | 3.64 ± 0.22 | 8.06 ± 0.00 |
| Product | 8.58 ± 0.01 | 233 ± 0 | 14.34 ± 0.17 | 241 ± 0 |
| Quotient | 11.14 ± 0.01 | 225 ± 0 | 19.54 ± 3.31 | 222 ± 0 |
| Exponential | 11.12 ± 0.20 | 1354 ± 0 | 16.49 ± 4.17 | 1480 ± 1 |
| Extract 3×3 matrix | 11.27 ± 0.01 | 1.57 ± 0.00 | 16.53 ± 2.05 | 1.66 ± 0.00 |

For n = 1, 7, 33, 1,027 and 4,099, use the [tail recurrence](../references.md#boostaccumulators-weighted-tails)
from seed 20261230. For each updated word u, take ((u >> 55)−256)/128.
Skip one scalar and group triples. Exclude input generation. Time
max(2, floor(2048/n)) calls per sample. Include seed construction,
evaluation, writing and disposing of n packed ten-double records.
In Boost evaluate f or exp(xy)+sin(z) by point from the native
tuple of variables. Store the primal, three first derivatives and
six distinct second derivatives in a reserved vector. Keep the
whole result and sample the first, middle and last records. The
driver includes widths 1, 2, 4 and 8. Selected medians follow.

| Batch | AMD 1 | AMD 4 | AMD 8 | AMD Boost | Intel 1 | Intel 4 | Intel 8 | Intel Boost |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Cubic 7 | 1077 ± 3 | 435 ± 14 | 456 ± 12 | 432 ± 0 | 1233 ± 5 | 435 ± 1 | 462 ± 1 | 703 ± 0 |
| Cubic 33 | 5006 ± 5 | 1213 ± 52 | 712 ± 1 | 1999 ± 2 | 5752 ± 7 | 1154 ± 2 | 1160 ± 2 | 3276 ± 1 |
| Cubic 4099 | 619436 ± 420 | 134388 ± 6806 | 69094 ± 220 | 246627 ± 310 | 731376 ± 6865 | 134194 ± 212 | 132570 ± 144 | 415256 ± 546 |
| Smooth 7 | 468 ± 1 | 239 ± 0 | 265 ± 1 | 1222 ± 3 | 479 ± 0 | 244 ± 1 | 262 ± 0 | 1688 ± 2 |
| Smooth 33 | 2177 ± 6 | 874 ± 1 | 666 ± 3 | 5754 ± 12 | 2216 ± 2 | 807 ± 3 | 799 ± 2 | 7920 ± 1 |
| Smooth 4099 | 282672 ± 250 | 103977 ± 206 | 76550 ± 86 | 713082 ± 976 | 287488 ± 371 | 123602 ± 433 | 114554 ± 798 | 993372 ± 3296 |

At width eight with seven points, narrowing to four, two and one
reduced cubic medians from 1,074 ± 1 to 456 ± 12 ns on AMD and
from 1,236 ± 1 to 462 ± 1 ns on Intel. The corresponding smooth
medians fell from 467 ± 3 to 265 ± 1 ns and from 479 ± 1 to
262 ± 0 ns. Width four had a lower median on both short batches.
For 4,099 cubic points, width eight benefited more on AMD.

The Boost nested object supports higher total orders than the ten
fields extracted here. The basic adapter also permits propagation
of constant seeds and structural zeros. Matrix extraction favored
Boost on both hosts. Kiln additionally validates finite derivatives
and coordinates. These times describe the specific expressions,
representations and compiler optimizations.

## Storage and builds

Trace `KGEN_CompilerRT_AlignedAlloc` in optimized, non-inlined
wrappers on both hosts. Basic operations made no allocations.
Each 4,099-point cubic batch at widths one and eight and smooth
batch at width eight requested 327,920 bytes once. Intel heaptrack
attributed 21,654 allocations to each external batch workload,
one per result including warmups. Native driver text increased
from 94,837 bytes on AMD and 104,475 on Intel with scalar tails
to the values below with narrowing.

| Build | Compile s | Compiler peak KiB | Text bytes | Max process KiB |
|---|---:|---:|---:|---:|
| AMD Kiln | 2.07 | 386596 | 115138 | 12032 |
| AMD Boost | 0.92 | 279272 | 46901 | 11776 |
| Intel Kiln | 3.51 | 381852 | 126288 | 19472 |
| Intel Boost | 1.41 | 327136 | 26831 | 13624 |
