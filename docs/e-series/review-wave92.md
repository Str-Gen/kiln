# E365–E368 · Sparse triangular solves

[Contract](../csr-solve.md) · [Boost.uBLAS checks](../references.md#boostublas-sparse-triangular-solves) · [Mojo driver](../../benchmarks/csr_solve.mojo)

## Evidence

At `c890574` the AMD locked wave passed formatting,
build, 3,687 reported cases, three standalone runners,
834 examples and eight package clients. Intel passed
the focused source checks and the final locked build
with all 13 new cases and four examples against the
package. These eight clients also ran on AMD under
AddressSanitizer and the generic x86-64 target, and
compiled to Linux AArch64 objects. Arm execution
is unverified. Separate negative probes rejected a
borrow after moving the owner and a width of three.

All 1,493,880 entries matched planted solutions and
Boost.uBLAS exactly, including reruns after changing
the tail dispatch. Each independent lane uses the
same fused operations as one-column substitution.
Native comparisons with dense packed triangles and
explicit transposes cover non-dyadic data. The timed
systems use exact dyadic updates so the different
rounding points of separate arithmetic and FMA
cannot affect the comparison.

## Reproduction

Use the [wave 59 configuration](review-wave59.md#reproduction),
CPU 3, three alternating process pairs and seven
batches per process following two warmups. Construct
the row-major CSR matrix and RHS outside timing.
Use orders 17 and 1,025. Include off-diagonals within
distance seven for one RHS and 23 otherwise. Drop
entries with (7i+11j) mod 5 = 0 or zero weight,
using weight ((3i+5j) mod 9 − 4)/16. Set each pivot
to two for a lower triangle or omit a unit diagonal
for an upper triangle. Build each RHS by applying the
system to ((17k+3) mod 29 − 14) at flat index k.
Start the borrowed RHS one double into storage.

For the reference, use the [same uBLAS types and
tags](../references.md#boostublas-sparse-triangular-solves)
with a vector for one column and a dense matrix for
several. Check input and output finiteness. Include
copying to an owned result on each side. Keep the
result and sum the first, middle and last elements.
Use max(1,8192 div (n·columns)) calls per batch.
All shared checksums agreed over 3,024 measurements.
The table reports median ± MAD in ns per complete solve.

| System and RHS count | AMD w1 | AMD w8 | AMD Boost | Intel w1 | Intel w8 | Intel Boost |
|---|---:|---:|---:|---:|---:|---:|
| Lower 7, n=17 | 462 ± 2 | 246 ± 1 | 2635 ± 6 | 470 ± 10 | 248 ± 6 | 5453 ± 527 |
| Lower 1, n=1025 | 4912 ± 9 | 5357 ± 16 | 6925 ± 24 | 4794 ± 55 | 5335 ± 118 | 7137 ± 112 |
| Unit upper 1 | 4568 ± 27 | 5382 ± 60 | 4231 ± 23 | 4704 ± 102 | 5465 ± 73 | 4294 ± 14 |
| Transposed 1 | 4949 ± 21 | 4903 ± 23 | 7420 ± 39 | 5592 ± 224 | 5246 ± 186 | 7817 ± 135 |
| Lower 7 | 59981 ± 992 | 28653 ± 120 | 3051788 ± 17136 | 63345 ± 272 | 31253 ± 278 | 3164849 ± 20417 |
| Lower 16 | 134944 ± 210 | 21693 ± 40 | 6838225 ± 24146 | 150062 ± 6678 | 25315 ± 413 | 7208291 ± 38456 |
| Unit upper 33 | 239211 ± 1943 | 52419 ± 210 | 62835898 ± 295958 | 240741 ± 1487 | 62248 ± 887 | 176142251 ± 131856 |
| Transposed 16 | 121223 ± 981 | 22594 ± 1001 | 195415 ± 661 | 113659 ± 380 | 25672 ± 385 | 469692 ± 6682 |

Except for the first row, n = 1,025. The upper
single-column system favors Boost on both machines.
The matrix RHS overloads in uBLAS triangular.hpp
iterate columns of A for each RHS column. Searching
for column entries in row-major compressed storage
is expensive here. Transposing the view changes
the direction of traversal. These figures apply
only to the specified layouts and overloads.

At `1bf5449` seven columns fell through to seven
scalar updates for w8. Checking finite values in
vectors and splitting the suffix into 4+2+1 lanes
cut the AMD median from 60,231 to 28,653 ns.
Even 16 columns went from 24,386 to 21,693 ns.
Intel's corresponding baseline medians of
140,645 and 58,804 ns had MADs of 38,620 and
14,002 ns. The final times were lower but the
variation limits attribution on Intel.

## Cost

Timing just the lower view validation with
max(4,32768 div n) calls per batch at n = 1,025
gave 476 ± 4 ns on AMD and 489 ± 1 ns on Intel.
Both hosts showed zero aligned allocations in
validation and one 57,400-byte result allocation
in each direct and transposed seven-column w8
solve. Intel heaptrack recorded 14,646 allocation
calls across the entire Boost driver including
setup and reporting.

| Build | Compile s | Compiler peak KiB | Text bytes | Max process KiB |
|---|---:|---:|---:|---:|
| AMD Kiln | 2.07 | 394388 | 94369 | 14592 |
| AMD Boost | 0.82 | 223884 | 35950 | 11776 |
| Intel Kiln | 3.53 | 411940 | 97882 | 21444 |
| Intel Boost | 1.35 | 260392 | 37592 | 13568 |
