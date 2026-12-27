# E225–E228 · Banded and triangular systems

[API](../banded-triangular.md) · [Panel](../references.md#boostublas-banded-and-triangular-systems) · [Driver](../../benchmarks/banded_triangular.mojo)

## Layout and traversal

Use the existing band prefix count to locate each borrowed row. A
nonempty band has a prefix of active rows. Each contributes at least
one cell, so iterating that prefix costs O(stored cells). No traversal
is needed for zero columns. Each source position maps to one distinct
transposed position. For a direct transposed product, adjacent source
cells update separate output columns, preserving the scalar order
within each column. Full SIMD blocks stay inside the row. A scalar
loop handles the rest.

For a lower triangle the number of stored cells preceding row i is
i(i+1)/2 with explicit pivots and i(i−1)/2 with unit pivots. For an
upper triangle count rows of decreasing length. The checked allocation
bound keeps these intermediate products representable. Solve lower
systems from the top and upper systems from the bottom. Each row
depends only on completed rows. Unit pivots need neither a read nor
a division. Each RHS column has an independent sum.

## Checks

All 492,308 fields matched Boost.uBLAS and independent dense models.
Native tests reconstruct right-hand sides from known solutions for
both orientations, both diagonal policies and widths 1, 2, 4 and 8.
They include zero dimensions, a huge empty axis, hidden cells, signed
zero pivots, shape overflow and nonfinite arithmetic. Separate compile
probes reject width 16 for both operations and a borrowed row used
after mutation.

## Timing

Median microseconds at order 257, AMD Threadripper PRO 9955WX, CPU 3.
Three processes each ran two warmups and seven timed samples. The band
has seven lower and five upper diagonals. The lower triangular solve
uses nine right-hand sides. All 1,890 checksums agreed over five sizes,
two native builds and Boost.

| Operation | Boost | Width 1 | Width 2 | Width 4 | Width 8 |
|---|---:|---:|---:|---:|---:|
| Aᵀx | 1.292 | 1.317 | 1.207 | 1.239 | 1.484 |
| Solve | 103.96 | 97.40 | 93.79 | 58.03 | 40.45 |

Keeping a block of columns in registers across the substitution loop
reduced the width-eight solve from 90.05 to 40.45 µs. Width two rose
from 83.12 to 93.79 µs as it reread the coefficients for more blocks.
The scalar traversal shares each coefficient across the row. For this
band width, two lanes gave the fastest transposed product.
