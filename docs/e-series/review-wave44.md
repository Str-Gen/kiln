# E173–E176 · Packed squares

[API](../packed-matrix.md) · [Comparison](../references.md#boostublas-packed-matrices) · [Driver](../../benchmarks/packed_matrix.mojo)

## Indexing and order

Row i in the lower triangle starts at i(i+1)/2. Row i in the upper
triangle starts at i(2n−i+1)/2. A reflected access swaps the indices
and conjugates a Hermitian value. Validate the packed size in
128-bit arithmetic before allocating. Twice this size fits in
an index because even the smaller element type occupies eight bytes.
Check the dense byte count separately before expanding.

A group of four adjacent rows has a shared off-diagonal segment.
For lower storage process that prefix before its four-by-four
diagonal block. For upper storage process the diagonal block first,
then the suffix. Each stored off-diagonal value updates the
accumulator of its row and the output for its reflected position.
SIMD combines independent reflected outputs. Fold lanes into each
row's running total in column order. Use one-row blocks for the
scalar path and for remaining rows. This preserves the same
dependency order at every width.

A rank-one update writes a fresh packed result once. Every row
covers a disjoint interval and the intervals partition the new
buffer. A flag accumulates finiteness for every lane and scalar
tail. No call raises until all slots have been written. Only then
can the completed buffer replace the old one.

## Checks

Compare a flat independent model, standard complex conjugation
and dense scalar matrix products. Cover strided sources, odd
orders, isolated off-diagonal values, cancellation, both triangles,
overflow inside a vector group and unchanged matrices on error.
Three negative builds reject unsupported widths for product and
update and use of a packed borrow after an update.

All 1,643,754 exact comparisons passed across 156 configurations,
284,028 dense cells, 143,940 packed cells and 3,852 product rows.
This includes the C++ fused model and exact dyadic Boost cases.
For general arithmetic allow 8(n+1) times binary64 epsilon times
the sum of absolute product terms, plus 10⁻³⁰⁰. Include the old
entry in the update scale. Of 215,910 bounded comparisons, 2,714
differed after rounding. The largest error used 1.26% of the
predeclared budget. Kiln additionally requires a real Hermitian
diagonal and rejects nonfinite inputs.

## Measurements

Use the [wave 42 compiler and CPU settings](review-wave42.md#measurements).
For orders 3, 17, 65, 257 and 513 take the reference formulas
with t = 0 and d = 1. Write at (i,j) for j ≤ i. Time construction
with checked writes, expansion into a dense complex matrix,
products with a new result and a pair of updates at +1 and −1.
Keep the results and consume a selected coordinate. Each of three
processes runs two warmups and seven measured batches with
max(2,⌊8192/n²⌋) repetitions. All 4,410 checksums matched.

Median ± median absolute deviation in ns at order 513 follows.
The initial vector product processed one row at a time. The
initial rank update copied its inputs and separately validated
the full result. The columns for both kernels use eight lanes.

| Workload | Initial Kiln | Final Kiln | Boost |
|---|---:|---:|---:|
| Build lower | 129,246 ± 51 | 129,791 ± 125 | 96,816 ± 60 |
| Expand Hermitian | 117,713 ± 1,652 | 116,576 ± 1,172 | 159,411 ± 646 |
| Product, lower | 75,965 ± 55 | 23,611 ± 41 | 130,067 ± 331 |
| Product, upper | 76,270 ± 80 | 24,652 ± 95 | 131,003 ± 436 |
| Update and restore, lower | 112,330 ± 226 | 35,920 ± 215 | 141,289 ± 301 |
| Update and restore, upper | 109,961 ± 220 | 37,512 ± 181 | 131,609 ± 341 |

For lower products the final scalar, two- and four-lane times
were 83,822, 23,701 and 23,516 ns. At order three the scalar took
21 ns and Boost took 12 ns. An eight-row block reached 20,120 ns
at order 513 and eight lanes. At order 65 it took 496 ns against
451 ns for the selected four rows. The four-row driver also used
78,451 bytes of text compared with 92,659 bytes for eight rows.

## Integration

Eight focused tasks took 4.8 seconds on four workers. Eight package
clients took 4.6 seconds on five. Formatting left 1,479 files
unchanged. The package measured 5,567,471 bytes. The lock stayed
unchanged. All 878 tasks passed in 339.8 seconds on seven workers.
The 440 runners covered 2,093 reported cases and three standalone
checks, alongside 438 examples. Generic x86-64 passed the 13
focused tests. The eight clients and driver compiled for generic
Linux AArch64. Intel and Arm execution are pending.
Documentation checks followed 666 relative links.
