# Sparse matrices with complex entries

Use `ComplexFloat64` from `std.complex`, zero-based indices and
`MatrixError`. The matrix owns its compressed rows. An empty axis is
valid. Copies duplicate the arrays and moves take constant time.

## Storage

[Assemble and read](../examples/complex_csr.mojo)

`ComplexCSRMatrix(rows, cols)` creates a zero matrix. To assemble one
from coordinates, pass a span of `ComplexSparseEntry(row, col, value)`
as the third argument. The matrix checks the dimensions, index bounds
and finite components. It borrows the input only during construction.
At each coordinate it adds the real and imaginary parts separately
using the [real CSR rule](sparse-matrix.md#canonicalization), rounding
once per component. Exact cancellations disappear. Each stored row has
unique, increasing column indices. Inputs in any order are accepted.

For m rows, t input triples and z nonzeros, construction takes
O(1 + m + t log(t+1)) worst-case time with O(1 + m + t) temporary
space. Storage takes O(1 + m + z). `rows()`, `cols()` and `nnz()`
take constant time, as do the read-only views `row_offsets()`,
`column_indices()` and `values()`. Use these spans before replacing,
moving or destroying the owner. Row i runs from offset i up to but
excluding offset i+1. A checked lookup `a[i,j]` costs O(log(d+2)) for
a row with d nonzeros. Missing entries read as complex zero.

## Products

| Method | Argument | Independent result |
|---|---|---|
| [`a.matvec[width](x)`](../examples/complex_matvec.mojo) | One value per column | Ax, one value per row |
| [`a.adjoint_matvec(y)`](../examples/complex_adjoint.mojo) | One value per row | Aᴴy, one value per column |
| [`a.matmul(b)`](../examples/complex_product.mojo) | `a.cols() == b.rows()` | Canonical compressed rows of AB |

Vector products check all input components and take O(1 + m + n + z)
time for n columns. The forward product uses width 1 by default.
Widths 2, 4 and 8 change the reduction order and can change low bits.
It uses O(width) scratch. The adjoint conjugates each entry while
accumulating into the result in row order, using constant scratch.
Nonfinite arithmetic fails. Use `--fp-mode contract=off` for comparisons.

For multiplication let P count pairs of nonzeros a(i,j) and b(j,k).
Each pair gives one rounded complex product. Sum those products with
the assembly rule. The method checks the temporary byte count before
allocation. Time is O(1 + m + z + P log(P+1)) and temporary space is
O(1 + m + P), independent of the output column count. P can greatly
exceed the result size. The arguments may alias. Neither changes.

Run `pixi run test-complex-csr` or `pixi run test-complex-product`.
See [wave 58](e-series/review-wave58.md) for measurements and limits.
