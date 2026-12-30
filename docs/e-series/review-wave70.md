# E277–E280 · Exact fixed matrices

[API and bounds](../exact-matrix.md) · [Reference procedure](../references.md#boostqvm-exact-integer-matrices) · [Driver](../../benchmarks/exact_matrix.mojo)

The determinant recurrence stores an entry for each subset of
columns. Differentiating the same recurrence backwards gives all
cofactors in one pass, even for singular matrices. Both passes
work in machine integers under a proven bound and use BigInts
otherwise. The public results always retain full precision.

## Evidence

The first AMD wave at `63121e1` passed 3,289 tests, three standalone
checks, 746 examples and eight package consumers. At `65c65fa` all
19 cases and four examples passed from source and package on both
hosts. The optimized AMD wave passed 3,290 tests, three standalone
checks, 746 examples and eight package consumers in addition to
format and build checks. All eight clients passed generic x86-64 builds
and AddressSanitizer runs on AMD and compiled to AArch64 Linux
objects. Arm execution remains unverified. Three negative probes
rejected invalid shapes and floating entries.

All 79,043 reference records agreed before and after specialization.
Compare with independent Boost.Multiprecision elimination and
direct QVM operations on their matching subsets. Include singular
matrices, pivot swaps, arbitrary-precision inputs and both signed
cutoffs for each size. Native tests verify both orders of the
adjugate identity and require exact inverse products.

## Reproduction

Use the [wave 59 hosts and flags](review-wave59.md#reproduction)
with `benchmarks/exact_matrix.mojo` at `65c65fa`. For each n in
2, 3, 4, 6 and 8 prepare 32 matrices. Start u at 20261230 and use
the [tail recurrence](../references.md#boostaccumulators-weighted-tails)
in row order. Take the high 32 bits modulo five, subtract two and
add 24 on the diagonal. For singular inputs overwrite the last row
with the first. For wide inputs reinterpret u as a signed word.
Cycle through the pool within each batch. Run three processes per
driver on CPU 3, reversing order in the middle pair. Use two
warmup and seven measured batches per process.

Measure a read-only view over 8,192 iterations. Otherwise use
max(8, floor(8192/(n 2ⁿ))) iterations, quartered with a minimum
of four for inverse and singular cases. Vary deleted coordinates
as (i mod n, (i+1) mod n). Keep results live through a compiler
barrier. Consume the scalar, selected entries, bit length plus
sign for large determinants or a caught rejection for singular
inputs. Include result construction and disposal. Input creation
is outside timing.

For QVM use `mat<int64_t,n,n>` where the same bound proves safe
signed arithmetic. Copy a minor to a smaller matrix, taking the
sole retained element directly for n = 2. Use `cofactor_impl` for
n ≥ 3 and `transposed` plus a separate determinant for the pair.
Use QVM inverse at n ≤ 4 with cpp_rational and wide determinants
with cpp_int. Disable expression templates for both and specialize
`is_scalar` as in the correctness panel. Include conversion from
Int64 for these operations. The C++ bounded scalar results stay
in Int64. Kiln checks admissibility and returns owned BigInts.
All 3,528 timed batches had consistent checksums on shared cases.

## Results

Median ns per call ± median absolute deviation. The number after
each operation is n. The read row is a control for input access.

| Operation | AMD Kiln | AMD QVM | Intel Kiln | Intel QVM |
|---|---:|---:|---:|---:|
| Read view 4 | 0.42 ± 0.00 | 0.27 ± 0.00 | 0.32 ± 0.00 | 1.77 ± 0.19 |
| Determinant 2 | 26.81 ± 0.46 | 1.57 ± 0.12 | 53.77 ± 16.89 | 2.25 ± 0.79 |
| Determinant 4 | 63.46 ± 0.63 | 3.05 ± 0.01 | 74.59 ± 3.16 | 3.13 ± 0.04 |
| Determinant 8 | 799 ± 1 | 12812 ± 10 | 817 ± 8 | 7042 ± 246 |
| Minor 4 | 47.10 ± 0.47 | 2.59 ± 0.07 | 49.77 ± 0.39 | 2.46 ± 0.03 |
| Cofactor 4 | 55.70 ± 0.46 | 2.89 ± 0.01 | 57.05 ± 0.23 | 2.59 ± 0.03 |
| All cofactors 4 | 330 ± 2 | 38.97 ± 2.73 | 312 ± 1 | 58.27 ± 0.20 |
| All cofactors 8 | 2795 ± 17 | 107983 ± 76 | 2896 ± 39 | 56392 ± 1694 |
| Adjugate and determinant 4 | 341 ± 4 | 17.21 ± 0.09 | 328 ± 7 | 12.84 ± 0.07 |
| Inverse 4 | 2310 ± 8 | 11034 ± 79 | 2249 ± 44 | 11548 ± 82 |
| Singular 4 | 66.34 ± 0.94 | 3095 ± 17 | 78.59 ± 1.34 | 2988 ± 52 |
| Inverse 8 | 11906 ± 25 | — | 12663 ± 104 | — |
| Wide determinant 4 | 1937 ± 14 | 598 ± 1 | 1841 ± 75 | 631 ± 8 |
| Wide determinant 8 | 51915 ± 462 | 2185840 ± 5139 | 47321 ± 489 | 2378307 ± 4937 |

QVM's generated small determinants had lower overhead. For n = 8
the subset method was faster on both hosts, including on wide
values. At `63121e1`, before the bounded path, the 8×8 small
determinant took 34,229 ± 59 ns on AMD and 32,427 ± 240 ns on
Intel. Wide determinants at the same size took 52,637 ± 249 and
47,005 ± 256 ns. The higher spread of the 2×2 Intel measurements
limits conclusions about small changes at that size.

## Memory and compilation

Trace `KGEN_CompilerRT_AlignedAlloc` through non-inlined wrappers
at optimization level 3 on the first 4×4 sample. Both hosts gave
the same counts. From `63121e1` to `65c65fa` the determinant fell
from 59 allocations requesting 372 bytes to one requesting four.
The cofactor table went from 155 allocations for 1,052 bytes to
17 for 68 bytes and the inverse from 251 for 1,716 bytes to
113 for 452 bytes. A wide determinant still needed 97 allocations
for 1,548 bytes. Stack scratch is separate. Intel heaptrack
recorded 3,195,467 allocations over the complete C++ driver
including warmup. Build figures cover all listed specializations.

| Build | Compile s | Compiler peak KiB | Text bytes | Max process KiB |
|---|---:|---:|---:|---:|
| AMD Kiln | 3.72 | 438320 | 260049 | 12032 |
| AMD Boost | 4.93 | 414564 | 315836 | 12032 |
| Intel Kiln | 7.13 | 432244 | 265626 | 19612 |
| Intel Boost | 12.34 | 482584 | 356769 | 13620 |
