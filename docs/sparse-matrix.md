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

For products with another CSR matrix or a batch of dense columns,
see [sparse products](sparse-products.md).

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

Order a copy by row then column if any adjacent pair is inverted.
No flattened coordinate can overflow because the two indices are
used separately. As in CLRS fourth edition §§8.2 and 8.3, count the
entries per row, take prefix sums and distribute them stably. Before
that, distribute by column if the c columns are fewer than the
comparisons a sort of each row would take, less an allowance of 4n.
Otherwise sort each row by column after its distribution. Scan entire equal-key runs before compacting. After each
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

For r rows, c columns and n triples with at most d in a row,
worst-case work is O(r+1+n+min(c,n log(d+1))). This is linear in
r, c and n for any order, and in r and n alone for ordered input.
Scratch is O(r+1+n) plus the column table when it is used. The copy
occupies 24n payload bytes, with up to 24n more for a distribution
by column or the sort of one row. Output lists are sized from z and retain
8(r+1)+16z payload bytes. The two peaks need not coincide. Exclude
input, descriptors, allocator rounding and fixed stack space. An
empty matrix still needs r+1 offsets. A column table never exceeds
the n log₂(2d) comparisons it saves, so c may be Int.max.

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
The native timings predate the counting distribution and describe
one stable comparison sort.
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

## C51 · Scaled addition

`a.scaled_add(b, alpha=1, beta=1)` returns a new CSR matrix for
αA+βB. Require equal shapes then finite scales, even on empty input.
Both operands are read-only and can be the same matrix. Validate
before allocating. A zero coefficient disables its stream. Reject
overflow of the rounded answer. Drop both signs of rounded zero
with no tolerance and preserve all other subnormals. Partial output
is discarded on any error.

In each row maintain the first unconsumed entry of each stream,
using `Int.max` as a sentinel for exhaustion. Consume the
smaller column, or both on equality. This extends an increasing
prefix without repeats since each input satisfies C49. At least
one cursor advances per comparison. This is the merge invariant
of CLRS fourth edition §2.3.1 applied to weighted keys.

Compute a lone term with one multiplication. For a common column,
round the exact two-product sum only once. If a scale has magnitude
one, fuse the other product with that exact signed term. Otherwise
try p=αx. For finite |p|≥2⁻⁹⁶⁸ the exact product has top exponent
at least −969, allowing a rounding carry. Its at most 106 consecutive
significand bits give a low bit no smaller than 2⁻¹⁰⁷⁴ in value.
Thus `alpha.fma(x,-p)==0` proves exactness and a second FMA suffices.
Below this threshold even a nonzero residual can round to zero.
Use the C49 bins when the test fails, including overflowing p.
These paths all implement the same rounding policy.

For z₁ and z₂ input entries and z results the worst-case time is
O(r+1+z₁+z₂). Each append is amortized O(1). The total number of
items copied by doubling is O(z) over the complete merge. The
result uses 8(r+1) offset bytes and 16z logical entry bytes, with
at most twice the entry capacity for nonempty output. Growth adds
at most another old array temporarily. Limit z to ⌊Int.max/16⌋
to bound byte counts including individual growth allocations.

Test 10×11 shapes from zero and four input lengths from seed
20261222, reversing operands with coefficients exchanged. Compare
exact dense dyadic models and all array invariants. Also test
disjoint tails, alias cancellation, invalid shapes, scales on empty
matrices, exact cancellation after product overflow, two half-unit
subnormal products, residuals around the exponent threshold and
failure without mutation. The [measurement](references.md#c51--scaled-csr-merge)
uses prebuilt CSR inputs. Compare a version omitting the p check
and one rebuilding from scaled triples. Rebuilding is equivalent
on these dyadic inputs only.

All 370,606 lines agreed on both hosts, including the 8,192
integer-reference trials with 1,282 overflows. Median times were
lower than the specified uBLAS adapter in all 25 groups per host.
That adapter also pays for an intermediate matrix and zero removal.

| 32,767 input triples per matrix | Intel native | Intel Boost | AMD native | AMD Boost |
|---|---:|---:|---:|---:|
| Shared columns, two scales | 2.72e+05 (2.8e+03) | 3.49e+06 (3.2e+03) | 8.06e+04 (1.9e+02) | 1.87e+06 (5.8e+02) |
| Shared columns, units | 1.14e+05 (4.9e+02) | 3.5e+06 (1.4e+04) | 7.75e+04 (3e+02) | 1.87e+06 (1.7e+03) |
| Scattered | 8.24e+05 (1.3e+04) | 6.34e+06 (9.4e+03) | 3.3e+05 (1.2e+03) | 3.27e+06 (2.2e+03) |
| Skew | 1.01e+04 (2.3e+02) | 4.47e+05 (1.4e+03) | 3.93e+03 (5) | 3.01e+05 (4.3e+02) |
| Cancellation | 6.66e+04 (4.8e+02) | 2.62e+06 (2.5e+03) | 5.16e+04 (1.8e+02) | 1.42e+06 (1.1e+03) |

The native rebuild was faster at seven scattered and skewed entries
on both hosts. The ordered merge was faster in the other 23 groups.

| Fixture | Intel native | Intel rebuild | AMD native | AMD rebuild |
|---|---:|---:|---:|---:|
| Skew, 7 | 373 (1.9) | 312 (2.1) | 182 (0.39) | 144 (0.16) |
| Scattered, 7 | 387 (2.5) | 332 (1.1) | 183 (3.3) | 154 (1) |
| Shared columns, 32,767 | 2.72e+05 (2.8e+03) | 2.72e+06 (5.1e+03) | 8.06e+04 (1.9e+02) | 1.01e+06 (1.6e+03) |

Detecting exact products helped on all ten ordered and skewed
non-unit groups on both CPUs. Unit-scale workloads bypass that
test on both paths. Differences on cancellation illustrate the
variation even between equivalent code paths. The test can also
be wasted work for inexact products. No timing here characterizes
the cost of a long series of such products.

| Fixture | Intel native | Intel no test | AMD native | AMD no test |
|---|---:|---:|---:|---:|
| Shared columns, 32,767 | 2.72e+05 (2.8e+03) | 1.3e+07 (2.9e+04) | 8.06e+04 (1.9e+02) | 4.3e+06 (5.8e+02) |
| Skew, 32,767 | 1.01e+04 (2.3e+02) | 1.68e+04 (81) | 3.93e+03 (5) | 5.89e+03 (0.5) |
| Cancellation, 32,767 | 6.66e+04 (4.8e+02) | 5.58e+04 (1.9e+02) | 5.16e+04 (1.8e+02) | 5.19e+04 (4.1e+02) |

## C52 · Packed band matrices

`BandedMatrix(r,c,l,u)` initializes just the cells with −u≤i−j≤l
to zero. Require nonnegative dimensions, 0≤l≤max(r−1,0) and
0≤u≤max(c−1,0). Empty axes store no cells. The constant-time
`rows()`, `cols()`, `lower()`, `upper()` and `stored_count()`
return the dimensions, diagonal counts and total packed length s.
Construction and independent copy cost O(1+s), moving costs O(1).
The only variable storage is 8s payload bytes.

For row i use [min(c,max(0,i−l)), min(c,i+u+1)). The number
of cells before row i is the sum of those right boundaries minus
the sum of the left boundaries. With F(n)=0 for n≤0 and otherwise
F(n)=m(m+1)/2+(n−m)m for m=min(n,c), F(n) sums min(k,c)
from k=1 to n. Hence the prefix is

    F(i+u) − F(u) − F(i−1−l).

Use signed 128-bit intermediates. Each triangular product is below
2¹²⁶. Each full sum is bounded by (i+u)c<2¹²⁷. Reject packed lengths
above ⌊Int.max/8⌋. Add the within-row displacement only for an
in-band cell. This gives O(1) checked access with no padding or
offset list. Both `a[i,j]` and `a.set(i,j,v)` reject out-of-range
indices. Outside the band, read +0 and reject writes, including
zero, with `storage_bounds`. Reject nonfinite in-band writes.
A failed update changes nothing.

`a.matvec(x)` requires c entries and a representable r-value
output. Check finite components over the union of active column
intervals. That union is a prefix ending at the last row's stop,
since successive starts advance at most one, with no gaps.
Require finiteness even for stored zeros. Ignore untouched columns.
Traverse the packed array once. Each row accumulates from +0 in
increasing column order by FMA, so after j products it contains
the specified rounded prefix. Empty rows return +0. A nonfinite
result is an error. Cancellation can lose relative precision and
intermediate overflow can prevent a finite exact sum. Inputs stay
unchanged. Time is O(1+r+s), bounded by O(1+r(1+l+u)), with
an owned 8r-byte output and O(1) scratch.

Enumerate every permitted band for r=0…9, c=0…10, totaling 2,576
configurations. Use C49's recurrence from 20261222, assign dyadic
values and compare against dense expansion and exact products.
Reject out-of-band writes at every absent position. Test invalid
indices, deep copies, nonfinite vector entries inside and outside
the active prefix, fused residuals, overflow and shapes at Int.max.
[Time](references.md#c52--banded-products) construction with writes,
matrix-vector multiplication on reused matrices, vector validation
and a rebuild followed by multiplication separately.

Both hosts matched all 2,598,341 lines. Construction with checked
cell writes lost to uBLAS in **all 20 groups per CPU**. The packed
format recomputes a wide prefix for every indexed write and checks
finiteness. The sequential product avoids those offset calculations.
Its median was lower in 20 groups on Intel and 19 on AMD. The
seven-row AMD diagonal was slower. At 32,767 rows, vector validation
alone for the tridiagonal took 18,024 (703) ns on Intel and
10,211 (1,758) ns on AMD. Differences include validation and the
adapters' traversal choices.

| Fixture | Intel native | Intel Boost | AMD native | AMD Boost |
|---|---:|---:|---:|---:|
| Build diagonal, 7 | 82 (0.37) | 49.3 (0.031) | 89.5 (0.16) | 22.5 (0.01) |
| Apply diagonal, 7 | 27.6 (0.32) | 67.7 (0.63) | 27.6 (0.036) | 27.2 (0.0051) |
| Build tridiagonal, 32,767 | 1.31e+06 (5.2e+03) | 1.06e+06 (1.4e+03) | 6.55e+05 (3.9e+02) | 1.87e+05 (3e+02) |
| Apply tridiagonal, 32,767 | 1.37e+05 (3.5e+03) | 4.89e+05 (9.1e+02) | 6.47e+04 (6.4e+02) | 1.97e+05 (2e+03) |
| Build lower-heavy, 32,767 | 7.3e+06 (8.2e+03) | 3.01e+06 (1.7e+03) | 3.57e+06 (6.2e+02) | 1.12e+06 (7.1e+02) |
| Apply lower-heavy, 32,767 | 5.72e+05 (5.1e+04) | 2.58e+06 (8.1e+02) | 2.08e+05 (7.3e+02) | 1.16e+06 (7.1e+03) |

Reusing a prepared band for multiplication had lower medians than
rebuilding on every call in all 20 groups per host. Construction
remains important when a caller applies a matrix only once.

| Fixture | Intel reused | Intel rebuilt | AMD reused | AMD rebuilt |
|---|---:|---:|---:|---:|
| Diagonal, 7 | 27.6 (0.32) | 96.9 (0.69) | 27.6 (0.036) | 103 (0.066) |
| Tridiagonal, 32,767 | 1.37e+05 (3.5e+03) | 1.45e+06 (4.3e+03) | 6.47e+04 (6.4e+02) | 7.21e+05 (6.6e+02) |
| Lower-heavy, 32,767 | 5.72e+05 (5.1e+04) | 7.79e+06 (6.8e+03) | 2.08e+05 (7.3e+02) | 3.78e+06 (3.7e+02) |
