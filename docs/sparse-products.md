# Sparse matrix products

Use `csr_matmul(a,b)` for a [canonical CSR](sparse-matrix.md)
result. For multiple dense right-hand sides use `csr_dense(a,b)`.
Both products accept `[width]` with 1, 2, 4, 8 or 16 lanes and
default to one. The inputs are borrowed without mutation and may
alias. The returned storage is independent.

```mojo
from datastructures import CSRMatrix, MultiArray, SparseEntry, csr_dense

def main() raises:
    var entries: List[SparseEntry] = [
        SparseEntry(0, 0, 2),
        SparseEntry(0, 1, -1),
    ]
    var a = CSRMatrix(1, 2, entries)
    var rhs = MultiArray[Float64, 2]([2, 5], fill=1, padding=3)
    rhs[1, 2] = 4
    print(csr_dense[4](a, rhs.view().matrix()))
```

Run `pixi run example-csr-matmul` for
[sparse cancellation](../examples/csr_matmul.mojo) and
`pixi run example-csr-dense` for [multiple right-hand sides](../examples/csr_dense.mojo).

## Arithmetic and errors

Let A be m by k and B be k by n. Start with the matrix product of
CLRS, fourth edition, section 4.1. Each output cell receives terms
A[i,p] B[p,j] in increasing p. Use binary64 fused multiply-add from
+0, as in `csr_matvec`. Skip implicit zeros. Preserve order within a
cell at every width. Results depend on that order and can differ
from a dot product with a single rounding at the end. Use the
pinned compiler with `--fp-mode contract=off` for verification.

A mismatch of inner dimensions raises `MatrixError.incompatible_shapes`.
A nonfinite result raises `arithmetic_failure`. No partial result
escapes on any failure. A zero inner dimension gives all zeros. A
zero outer dimension gives an empty result of the requested shape.
Assume enough memory for representable inputs, output and scratch.

## F031 · CSR times CSR

[csr_matmul](../src/datastructures/csr_matmul.mojo) returns a
`CSRMatrix`. Each row has strictly increasing column indices. The
offsets start at zero and end at the number of stored results. Omit
both signs of zero, including exact cancellation. Reject an
unrepresentable number of stored output elements or cursor records
with `MatrixError.storage_bounds`.

For output row i, each stored A[i,p] selects row p of B. Define Pᵢ
as the sum of those row lengths and hᵢ as the number of nonempty
selected rows. These lengths count **all** generated products,
including those that cancel. One pass over the A row computes Pᵢ
and the smallest interval containing the selected columns. Distinct p
ensure Pᵢ ≤ B.nnz(). Skip the row when Pᵢ = 0.

- **Compact range.** If the span sᵢ of the enclosing interval fits in
  an Int byte count of Float64 cells and is at most 4Pᵢ, reuse a
  zeroed buffer indexed relative to its left endpoint. Process the
  selected B rows in order. Within each one, the column indices are
  distinct. A full group whose first and last indices differ by w−1
  must be contiguous. Otherwise gather and scatter using the validated
  indices. Tail entries are scalar. After the last contribution the
  buffer holds the complete ordered sums. Validate the totals and
  count set bits in the nonzero masks before growing both result
  lists once for the row. A second pass stores complete live groups
  with consecutive column indices, drains partial masks from lowest
  to highest lane and restores the active prefix to zero. Both passes
  use the same zero predicate, including for the scalar tail.
- **Wide range.** Merge the sorted column streams with a binary heap.
  One cursor per nonempty stream identifies its next contribution.
  Compare first by column, then by position in the A row. Advance
  only the minimum cursor, replacing an exhausted stream by the final
  heap item. The shared [sift-down operation](../src/datastructures/selection.mojo)
  restores the heap invariant. Every term for a column is consumed
  before the first term for the next one. This remains practical
  even if n is Int.max and only two columns occur.

- **Wide range after much merging.** Charge each wide row Pᵢ for every
  heap level beyond the fourth. When the charges exceed n, extend the
  zeroed buffer to all n columns and use it for the remaining wide
  rows. List a column when its sum is zero before a term, then store
  the nonzero sums in list order and clear them. A column listed twice
  after cancellation is stored once. Finally [transpose](sparse-matrix.md#c50--linear-transpose)
  the result twice, which orders every row by stable counting.

The extra work after reading the row is O(Pᵢ+sᵢ) for compact ranges,
O(Pᵢ log(hᵢ+1)) for merged ones and O(Pᵢ) for scattered ones. Each heap
cursor advances exactly once per generated term. With P = ΣPᵢ and
h = max hᵢ the worst-case total is
O(1+m+A.nnz()+P+min(n, P log(h+2))), including amortized output growth
and the final transposes. This is linear in the terms and the shape.
Without the full buffer, scratch is O(1+h+s), where s is the largest
compact interval used, at most 4 max Pᵢ. With it, scratch is O(n+P),
where n is less than the merging already charged. Output needs
O(1+m+C.nnz()) storage. Empty maxima are zero.

## F032 · CSR times dense

[csr_dense](../src/datastructures/csr_dense.mojo) returns a flat
row-major `List[Float64]` of length mn. Pass a borrowed
[MatrixView](dense-matrix.md), including transposes, offset panels,
stepped columns or reversed axes. Rank-two [tensor views](multi-array.md)
provide `matrix()`. A custom type conforming to `DenseRows` can
generate values on demand.

- `rows()` and `cols()` return fixed nonnegative sizes in O(1).
- `row_block[w](row,col)` returns a `SIMD[.float64,w]` of consecutive
  logical values starting at col. The caller supplies a valid row
  and 0 ≤ col ≤ n−w. Support width one and the requested product
  width in O(w) or better. Values must remain stable and agree across
  widths. The operation may revisit cells.

Negative dimensions or a result byte count exceeding Int raise
`MatrixError.invalid_shape`. Validate every logical RHS value for
finiteness, even in unused rows or when m is zero. Nonfinite values
raise `nonfinite_input`. Only logical cells participate. Padding
may contain arbitrary values.

The inner loop accumulates independent column blocks for a single
row of A. Each stored value is broadcast across the block. Four
groups share the same sparse row traversal when enough columns
remain. Finish with one group at a time and scalar tails. For
each lane the recurrence and term order match one application of
the sparse matrix to that column. Empty rows return positive zeros.
The matrix adapter loads contiguous columns directly. For other
strides it constructs each block from unrolled lane reads, using
an explicit gather on AVX-512F targets.

Worst-case work is O(1+n(m+k+A.nnz())) including validation and
output initialization. Scratch space is O(w), excluding storage
belonging to a supplied row source. The output owns mn cells.

## Verification

The pinned stdlib supplies List, Span, Array, SIMD math and pointer
operations. Kiln supplies the matrix formats. The [CSR tests](../tests/test_csr_matmul.mojo)
use nested dense products over exactly representable inputs, explicit
row offsets, a nonassociative 41-stream merge and an FMA rounding
witness. The [dense tests](../tests/test_csr_dense.mojo) compare with
`matmul_scalar` and repeated `csr_matvec`, check unaligned offsets,
nonfinite padding, generated rows and signed strides.
Run `pixi run test-csr-matmul` and `pixi run test-csr-dense`.
See [Boost.uBLAS comparisons](references.md#ublas-products) and
[wave eight](f-series/review-wave08.md). Its timings predate scattered
rows, which only start at 32 streams.
