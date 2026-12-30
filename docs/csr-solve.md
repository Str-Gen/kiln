# Sparse triangular substitution

[Source](../src/datastructures/csr_solve.mojo) · [Canonical compressed rows](sparse-matrix.md) · [Boost checks](references.md#boostublas-sparse-triangular-solves)

## Lower systems

`csr_lower(a)` validates a square lower triangular
`CSRMatrix` with nonzero diagonal and returns a
`CSRTriangular` view. Use `csr_lower[True](a)` to
request unit pivots. A unit pivot may be absent or
stored as one. This includes rows with no entries.
Use `order()` to get n in O(1). The immutable view
borrows its matrix, takes constant storage and
copies in O(1). Finish all borrows before moving
or destroying the owner.

Construction checks square shape then visits rows
in increasing order. Columns are strictly increasing
and all stored values are finite and nonzero.
Thus the last entry alone suffices to check a lower
row. A column above the row index or a stored
non-unit pivot in unit mode raises
`MatrixError.invalid_shape()`. A missing explicit
pivot raises `singular_pivot(i)` at its zero-based
row. A duplicate sum that cancels has already
been removed during CSR construction. Validation
costs O(1+n) time even on a dense triangle.

`view.solve(rhs)` checks the borrowed vector's length
against n then checks every value for finiteness.
Errors are `incompatible_shapes()` and `nonfinite_input()`.
Before solving row i, all its earlier dependencies
already hold their solutions. Subtract the stored
off-diagonal terms with one fused multiply-add each
in ascending column order. Divide by the pivot in
explicit mode. This solves the next equation and
extends the invariant. An unrepresentable result
raises `arithmetic_failure()`. No pivoting or
conditioning estimate is implied.

Return an independent list, empty for n = 0. No
mutation, partial result or borrowed RHS escapes.
The solve costs O(1+n+nnz) time with constant
scratch besides the output. Implicit zeros do no
arithmetic, which can affect the sign of a zero.

## Upper systems

`csr_upper(a)` and `csr_upper[True](a)` have the
same borrowing, error and cost contracts as their
lower counterparts. Check the first entry in
each row for an invalid column below the diagonal
and for the pivot. Validation still proceeds in
ascending row order. During substitution, solve
from row n−1 down to zero and visit stored
off-diagonal columns in descending order.
Each dependency then belongs to a row already
solved. This order also matches the packed
upper solver on shared nonzero terms.

## Transposed solve

`view.solve_transpose(rhs)` has the same input,
output, error and cost contract. Reverse the row
order of substitution. Each stored row of A is
a column of Aᵀ. The working vector holds each
unsolved right-hand side minus the contributions
from solved columns. Divide the next entry by the
original diagonal when explicit, then subtract
the solved value times each stored off-diagonal
entry from its destination. Each update uses one
fused operation. All targets are unsolved and
distinct within a step. Thus this maintains the
invariant with the same update order as solving
the explicit transpose. Any nonfinite intermediate
persists through subsequent finite updates and
is rejected when its row is solved. No transpose
or extra vector is stored.

## Several right-hand sides

`view.solve_many[width, transpose](rhs, columns)`
accepts a row-major n by columns span and returns
a new list in that order. Width defaults to 1
and also permits 2, 4 and 8. Transpose defaults
to false. Reject negative columns with
`invalid_shape()`, a length mismatch or product
overflow with `incompatible_shapes()` and a result
byte count that cannot fit with `storage_bounds()`.
Validate finiteness before starting. The same
arithmetic and nonmutation rules apply, including
on errors. An empty extent gives an empty result.

Columns have no dependencies on each other.
Each full-width group carries out independent
systems with the same per-column order as a
single solve. The trailing partial row uses descending powers
of two below the requested width, each at most once,
without crossing into another row. For c columns,
time is O(1+(n+nnz)c), including the output copy.
Scratch besides the returned list is O(width).
