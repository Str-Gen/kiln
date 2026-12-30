# Sparse matrix transforms

Use [canonical compressed rows](sparse-matrix.md) for matrix
storage and [compressed vectors](sparse-vector.md) for sparse
factors and extracted diagonals. These operations borrow their
inputs and return independent storage. They never invalidate
existing views of the inputs.

## E309 · Signed diagonals

`csr_diagonal(a, offset=0)` returns a `SparseVector` containing
the cells with column minus row equal to the offset. Positive
offsets are above the main diagonal. Index zero is on the top
or left edge. Missing entries read as +0.

For an m by n rectangle and offset k, return length zero
if k ≤ −m or k ≥ n. Otherwise set i = max(−k,0) and
j = max(k,0). The length d is min(m−i,n−j), also zero for an
empty axis. The first check avoids negating `Int.min`. The
length bound ensures both sums i+t and j+t fit for every
0 ≤ t < d, even with `Int.max` logical columns. Each
diagonal entry is exactly a[i+t,j+t]. Appending only nonzeros
in increasing t gives the canonical representation directly.

For rₜ stored entries in the corresponding row, binary search
takes O(log(2+rₜ)) comparisons. Over the diagonal this gives
O(1+d+Σ log(1+rₜ)) worst-case work. Equal endpoint offsets
identify an entirely empty row range in O(1). The result
uses O(1+z) space for z stored diagonal entries and O(1)
additional scratch. The signature propagates `MatrixError`
from the checked constructors and indexer. No offset is
invalid for a well-formed matrix.

The pinned stdlib supplies `Span.binary_search_by` for sorted
rows. The [native tests](../tests/test_csr_diagonal.mojo)
check every searched coordinate against that primitive and
use a separate dense model for geometry and duplicates.
Run `pixi run test-csr-diagonal` and
`pixi run example-csr-diagonal` for the
[superdiagonal example](../examples/csr_diagonal.mojo).

## E310 · Row scaling

`csr_scale_rows[width](a, factors)` forms diag(factors) A.
Supply an `ImmSpan[Float64, _]` or a `SparseVector` whose
length equals the row count. The sparse overload treats
missing factors as zero. A zero factor clears that row
without reading its stored values. Empty shapes are preserved.
The factors can borrow storage from a.

Check length first or raise `MatrixError.incompatible_shapes()`.
Validate every dense factor before multiplication, even for
empty rows. Nonfinite factors raise `nonfinite_input()`.
Sparse factors are already finite by construction. Multiply
each surviving entry in binary64, omitting either sign of
rounded zero, including underflow. Reject nonfinite results
with `arithmetic_failure()`. No partial result escapes.

The product with a diagonal matrix has at most one term for
each cell. Thus multiplying in row order preserves the
strictly increasing columns and introduces no new coordinates.
The row end offset is the number of values emitted so far.
A whole SIMD group of nonzero products can be stored directly.
For a partially live group, visiting set bits in increasing
order preserves column order. Each row handles its own tail.
Widths 1 (default), 2, 4, 8 and 16 agree exactly.

For m rows, k stored entries in rows with nonzero factors
and z surviving products, both overloads take O(1+m+k)
work. The sparse overload advances one cursor through at
most m factors. Appending to the two lists is amortized
constant per entry. Use O(1+m+z) result storage and O(width)
scratch, allowing temporary list growth within the result
space bound. No workspace scales with the column count.

Run `pixi run test-csr-scale-rows` for the
[dense and diagonal-product checks](../tests/test_csr_scale_rows.mojo)
and `pixi run example-csr-scale-rows` for
[weighted observations](../examples/csr_scale_rows.mojo).

## E311 · Column scaling

`csr_scale_columns[width](a, factors)` forms A diag(factors).
Use one factor per column. The input types, widths, validation
order, failure behavior, empty shapes and result ownership
match [row scaling](#e310--row-scaling). A missing or zero
factor clears its column. The same product and ordered
compaction code handles underflow and overflow.

For a dense span, validate all n factors and visit each
stored entry once. A sorted group of w distinct columns
is consecutive exactly when the endpoint difference is w−1.
Use a contiguous load in that case, otherwise gather. Total
work is O(1+m+n+nnz) for m rows.

For a sparse factor vector with s entries, intersect each
row's sorted columns with the sorted support. Skip a smaller
head and all its successors below the other head by exponential
search and binary refinement. These entries cannot match a
later position in the other list. At a match, multiply a
full group if all indices agree, otherwise multiply a single
pair. Both cursors advance monotonically.

A skip of t elements costs O(log(1+t)), also O(t). The
skips within each matrix row therefore cost O(row nnz).
Each skip in the factor vector costs O(log(2+s)) and
either ends the row or reaches an index at least as large
as the current column. The next step consumes at least
one matrix entry. Thus total work is O(1+m+nnz log(2+s)).
An empty factor support gives an all-zero result in O(1+m).
Both overloads use O(width) scratch and O(1+m+z) result
space for z nonzeros. Sparse weights require no allocation
proportional to the logical column count.

Run `pixi run test-csr-scale-columns` for the
[tests](../tests/test_csr_scale_columns.mojo) and
`pixi run example-csr-scale-columns` for the
[billion-column example](../examples/csr_scale_columns.mojo).
