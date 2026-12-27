# Banded and triangular systems

Use `Float64` cells and zero-based indices. Both types own their
storage. Copies are independent and moves take constant time. All
checked failures use `MatrixError`. The standard library provides
spans, lists, arithmetic and SIMD operations. Kiln supplies the layout
and solves. Use `--fp-mode contract=off` for the comparisons below.

## Banded rows and transpose

[Read rows or transpose](../examples/banded_matrix.mojo) · [Multiply](../examples/banded_product.mojo)

The existing [BandedMatrix](sparse-matrix.md) stores cells satisfying
`-upper <= row - col <= lower`. `band_row(i)` borrows its stored row,
including zeros, in increasing column order. Its first column is
`min(cols, max(0, i - lower))`. The span can be empty, costs constant
time and expires before mutation, movement or destruction. A bad row
raises `index_out_of_bounds`.

`transpose()` returns an independent matrix with dimensions and
bandwidths exchanged. Time and storage are O(1 + stored cells), even
for an empty axis. `transpose_matvec[width](x)` computes Aᵀx directly.
Pass one element per row. Only components touching stored cells must
be finite. The new list has one element per column. Each sum uses
fused multiply-add in increasing row order. Time is O(1 + columns +
stored cells) with O(width) temporary storage. Invalid lengths, byte
counts and nonfinite sums fail before any result escapes.

## Packed triangular systems

[Store a triangle](../examples/triangular_matrix.mojo) · [Solve a system](../examples/triangular_solve.mojo)

`TriangularMatrix[upper, unit_diagonal](n)` starts with zeros in the
selected triangle. Both flags default to false. `order()` returns n.
`stored_count()` is n(n+1)/2, or n(n−1)/2 for a unit diagonal.
Construction checks the order and allocation size. It costs linear
time in the packed length plus one. Read a cell with `a[i,j]` and
write with `a.set(i,j,value)`, both in constant time. The opposite
triangle reads as zero and a unit diagonal as one. Writes there raise
`storage_bounds` even if the new value agrees. Stored values must be
finite.

`solve(b)` returns a new solution vector. `solve_many[width](b,k)`
takes n × k values in row-major order and returns the same layout.
Use width 1 (default), 2, 4 or 8 here and for the band product.
Check shape and finite inputs before checking explicit pivots in row
order. A signed zero raises `singular_pivot(i)`. Empty systems and
zero columns return an empty list without division. A nonfinite
solution raises `arithmetic_failure`. No inputs change. The solve
takes O(1 + n²k) time and O(width) scratch in addition to the result.
Small nonzero pivots are legal. Assess conditioning separately.

Run `pixi run test-triangular-solve` or `pixi run test-banded-product`.
See [wave 57](e-series/review-wave57.md) for measurements and bounds.
