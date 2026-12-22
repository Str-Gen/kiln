# Sparse and structured matrices

Use [the native module](../src/datastructures/sparse_matrix.mojo),
[examples](../examples/sparse_matrix.mojo) and [tests](../tests/test_sparse_matrix.mojo).
Run `pixi run example-sparse-matrix` or `pixi run test-sparse-matrix`.
The [driver](../benchmarks/sparse_matrix.mojo) uses the [two-host
protocol](horizon.md#verification-method). Report median ns per operation
(MAD) from seven repetitions after two warmup batches on CPU 3.
All data structures use Int indices and binary64 arithmetic with gradual
underflow, nearest-even rounding and `--fp-mode contract=off`.
Allocation requires enough memory. Checked failures raise `MatrixError`.
The pinned stdlib supplies List, Span, Dict, integer operations, sort
and scalar math. Its collections and algorithm sources have no
corresponding matrix containers. Leave implementation fields private.

## C49 · From triples to compressed rows

Build `CSRMatrix(rows, cols)` for all zeros or add a span of
`SparseEntry(row, col, value)` as the third argument. Either dimension
may be zero. Reject negative dimensions, an offset array too large
for an Int byte count, out-of-range coordinates even with zero weight,
nonfinite weights and final overflow. Validate in input order before
sorting. Inputs are never changed or retained, including on failure.
A copy duplicates the arrays, a move transfers them. The public API
provides no mutation. Borrowed spans from `row_offsets()`,
`column_indices()` and `values()` remain valid only while the owner
is alive and stationary. Those operations and `rows()`, `cols()`,
`nnz()` take constant time and space. Checked lookup `a[i,j]` uses
lower bound in one sorted row of length d in O(log(d+2)) worst-case
time and O(1) space. A missing entry reads as +0.

### Canonicalization

Sort a copy by row then column if any adjacent pair is inverted.
No flattened coordinate can overflow because the comparator uses
the two indices separately. As in CLRS fourth edition §§2.3 and 8.2,
merging runs brings equal keys together, and prefix sums give rank
boundaries. Scan entire equal-key runs before compacting. After each
run, the output prefix contains precisely the nonzero sums of the
completed coordinates, once each, in increasing key order. Writes
cannot reach the next run. Count retained items into offset i+1 for
row i. The cumulative sum gives the number preceding each row and
the final total z. Consecutive equal offsets represent an empty row.

Each duplicate group is summed exactly and rounded once, independent
of input order. Omit either signed zero, with no epsilon cutoff.
For one or two terms use the value or a single binary64 addition.
For larger groups multiply each term by one in the [C41 exact
accumulator](quadrature.md#exact-summation-and-rounding). The shared
helper takes units of 2⁻²¹⁴⁸ for full products, giving a low cut of
1,074 bits and a top-bit overflow threshold above 3,171. Half-products
retain the original C41 constants. The same 72 bins suffice because
the number of terms is bounded by the addressable input length.
The cost of initializing them can dominate short duplicate groups.

For r rows and n triples, worst-case work is O(r+1+n log(n+1)),
linear for ordered input, with O(n) scratch. Pinned stable sort uses
fixed-size insertion runs and iterative merges. Each merge level
moves O(n) items. The copy occupies 24n payload bytes, with up to
24n more during sorting. Output lists are sized from z and retain
8(r+1)+16z payload bytes. The two peaks need not coincide. Exclude
input, descriptors, allocator rounding and fixed stack space. An
empty matrix still needs r+1 offsets. There is no column-sized table.

### Checks and measurement

Use seed 20261222, all 10×12 shapes starting at zero, five draw
counts through 511 with explicit cancellation, and forward and
reversed inputs. Compare dense accumulation, a Dict with sorted keys,
every cell and the three arrays. Also exercise the largest legal
column index, invalid coordinates and shapes, changed input storage,
nonfinite values, half-ulp ties and cyclic shifts of cancelling
largest-finite weights with a residual as small as 2⁻¹⁰⁷⁴.
A separate compiler probe rejects mutation through the value span.

Time whole construction and destruction, paired with the [uBLAS
adapter](references.md#c49--compressed-rows). Separately time
validation and order detection without allocation. Each batch
alternates two prepared lists. Check every fixture against a Dict
and compare complete external arrays before interpreting checksums.
The four patterns are ordered, scattered, concentrated on 20 cells
and adjacent cancelling pairs with one remaining entry.

Both hosts matched 197,041 lines, including 4,096 arbitrary-exponent
trials with 259 overflows checked by integer arithmetic. Replaying all
4,642 C41 records preserved their bits. The native construction median
was lower in 19 of 20 groups on Intel and all 20 on AMD. The short
skewed Intel fixture shows the cost of the general duplicate path.
Ordered input benefits from skipping the sort, and uBLAS uses a
different allocation and transfer strategy. For 32,767 scattered
entries validation alone took 23,089 (992) ns and 20,701 (5) ns
respectively. Timings cover only exactly representable small sums.

| Fixture | Intel native | Intel Boost | AMD native | AMD Boost |
|---|---:|---:|---:|---:|
| Ordered, 7 | 232 (3.2) | 244 (2.4) | 82.4 (1.9) | 296 (3.9) |
| Skew, 63 | 2.8e+03 (12) | 2.45e+03 (19) | 2.23e+03 (2.9) | 3.88e+03 (2) |
| Ordered, 32,767 | 1.41e+05 (1.1e+03) | 1.51e+06 (3.6e+04) | 1.24e+05 (1.2e+03) | 1.85e+06 (1.3e+03) |
| Scattered, 32,767 | 2.11e+06 (3.5e+03) | 4.31e+06 (8.8e+03) | 1.9e+06 (2.6e+03) | 5.2e+06 (2e+03) |
| Skew, 32,767 | 2.17e+06 (2.6e+04) | 3.31e+06 (1.2e+04) | 1.91e+06 (9.8e+02) | 4.06e+06 (1.8e+03) |
| Cancellation, 32,767 | 6.68e+04 (1.6e+03) | 1.13e+06 (8.2e+03) | 6.89e+04 (1.2e+02) | 1.51e+06 (1.3e+03) |

## C50 · Linear transpose

`a.transpose()` returns an independent CSR value, preserving every
stored weight exactly. It also preserves zero dimensions in the
exchanged shape. Reject the operation without mutation when c+1
output offsets cannot be represented in Int bytes.

Use the counting-sort distribution idea of CLRS fourth edition
§8.2. Count the occurrences of each column j at offset j+1. A
prefix sum gives each destination row a disjoint interval of exactly
that length. Use the start as a cursor. Visit input rows i in order
and append each (i,value) to its destination. Before each write the
cursor equals the interval start plus the number already sent there.
A given column occurs at most once in each input row, hence destination
columns strictly increase. When finished all cursors point at interval
ends. Shift them right by one in reverse order and restore offset zero.
Empty rows require no special adjustment. An all-zero matrix needs
only a fresh correctly sized offset list.

This takes O(r+c+z+1) worst-case work for r rows, c columns and z
stored entries. Each entry is written once after output initialization.
The output takes 8(c+1)+16z payload bytes. Scratch outside the output
is constant. No sort or cursor array is allocated.

Check 13×14 shapes with four counts each, using the C49 generator
from seed 20261222. Verify every offset, column, value and lookup
against a dense transpose and a second transpose against the original.
Exercise 1,025 entries sharing one column, alternate empty rows and
an unrepresentable result shape. Time [materialization](references.md#c50--materialized-transpose)
on prepared inputs. Also compare with emitting swapped triples from
the same CSR and rebuilding through C49, including the temporary list.
The cancellation fixture retains just one entry, the skew fixture
at most twenty. Sizes in the table are original triple counts.

Both hosts matched all 386,179 lines. The direct transpose had
lower medians in all 20 groups on each host against each baseline.
The tested uBLAS sparse row-major assignment traverses a transposed
expression by rows. In this layout `compressed_matrix::find1` can
search one source row after another for a fixed column. Even with
one retained item, the shape can dominate cost. These results apply
only to the specified materialization and orientation. The native
rebuild has a much smaller penalty on that same one-item case.

| Fixture | Intel native | Intel Boost | AMD native | AMD Boost |
|---|---:|---:|---:|---:|
| Ordered, 7 | 53.9 (0.12) | 392 (0.95) | 61.3 (0.91) | 210 (2.2) |
| Scattered, 32,767 | 3.22e+05 (1.5e+04) | 6.2e+07 (5.8e+05) | 5.15e+04 (2.4e+02) | 3.47e+07 (2.6e+04) |
| Cancellation, 32,767 | 6.94e+03 (26) | 1.91e+07 (1.4e+04) | 2.93e+03 (5) | 9.4e+06 (1.7e+03) |

| Fixture | Intel native | Intel rebuild | AMD native | AMD rebuild |
|---|---:|---:|---:|---:|
| Ordered, 7 | 53.9 (0.12) | 101 (0.64) | 61.3 (0.91) | 107 (1.2) |
| Scattered, 32,767 | 3.22e+05 (1.5e+04) | 4.07e+06 (4.7e+03) | 5.15e+04 (2.4e+02) | 1.7e+06 (4e+03) |
| Cancellation, 32,767 | 6.94e+03 (26) | 8.56e+03 (72) | 2.93e+03 (5) | 3.72e+03 (9.5) |
