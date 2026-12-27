# E177–E180 · Tensor contractions

[API](../tensor-products.md) · [Comparison](../references.md#boostublas-tensor-products) · [Driver](../../benchmarks/tensor_product.mojo)

## Address and arithmetic order

Separate the shared coordinates of a sum from the free coordinates
of the result. Each axis carries a step for each input, with zero
for an independent input. Carry to the next coordinate by undoing
only steps already taken. This avoids reading gaps and avoids
forming a pointer past a descending matrix row.

Combine adjoining output axes when both source offsets keep their
respective increments across row boundaries. Ignore unused strides
on singleton dimensions. A SIMD group stays within the resulting
run and uses a broadcast, a contiguous load or individual strided
loads for each operand. Complete every reduction in the same order.
On failure inspect the first affected lane to classify its factors.
Uninitialized storage is private, trivially destructible and filled
in disjoint runs before the result becomes visible.

## Checks

All 2,560 comparisons with Boost.uBLAS agreed. These covered
533,171 outer products, 4,832 vector outputs, 42,911 matrix
outputs, 13,716 paired outputs and 512 full reductions for
595,142 values. All terms and partial sums were exactly representable.
The native tests include independent indexing, cancellation,
empty dimensions, negative matrix strides, overlapping inputs,
permutations, padding and classification of failures. Four invalid
widths and one invalid axis count failed to compile as intended.

## Measurements

Use the [wave 42 compiler and CPU settings](review-wave42.md#measurements).
For n in 3, 9, 17, 33 and 65 fill dense shapes (3,n,n), (n,3,n),
(n+1,n), (3,n) by (((fi+19) mod 97)−45)/8 at flat index i,
using f of 107, 179, 241 and 151 respectively. Time creation of
each new result and consume its last cell. Pair axes (2,0) with
(0,1). Use the first row of the matrix for the vector. Use
max(1,⌊4096/n³⌋) repetitions, or max(2,⌊4096/n²⌋) for vectors.
Three processes each ran two warmups and seven timed batches.
All 5,775 checksums matched.

Median ± median absolute deviation in ns at n = 65 follows.
Both vectorized columns use 16 lanes. The initial version kept
separate output rows.

| Workload | Scalar | Initial | Joined runs | Boost |
|---|---:|---:|---:|---:|
| Outer | 412,753 ± 3,355 | 175,114 ± 1,882 | 117,117 ± 4,837 | 374,385 ± 11,337 |
| Middle axis, vector | 5,899 ± 50 | 857 ± 6 | 862 ± 11 | 3,761 ± 26 |
| Last axis, vector | 5,859 ± 45 | 4,362 ± 10 | 4,342 ± 15 | 3,600 ± 16 |
| Middle axis, matrix | 393,725 ± 2,183 | 56,606 ± 220 | 55,054 ± 320 | 229,747 ± 6,069 |
| Two pairs | 565,874 ± 731 | 72,670 ± 882 | 71,989 ± 1,733 | 988,472 ± 5,769 |

Joining benefits the outer product most. For the strided last-axis
product four lanes measured 3,350 ± 316 ns. The best group size
depends on the input steps and the number of free cells.

## Integration

Eight focused tasks took 5.4 seconds on four workers. Eight package
clients took 5.3 seconds on five. Formatting left 1,493 files
unchanged. The package measured 5,645,149 bytes. The lock stayed
unchanged. All 886 tasks passed in 344.6 seconds on seven workers.
The 444 runners covered 2,107 reported cases and three standalone
checks, alongside 442 examples. Generic x86-64 passed the 14
focused tests. The eight clients and driver compiled for generic
Linux AArch64. Intel and Arm execution are pending.
Documentation checks followed 673 relative links.
