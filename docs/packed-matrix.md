# Packed symmetric and Hermitian matrices

[Symmetric storage](../examples/symmetric_matrix.mojo) · [Multiply](../examples/symmetric_matvec.mojo) · [Hermitian storage](../examples/hermitian_matrix.mojo) · [Rank-one update](../examples/symmetric_rank_one.mojo) · [Review](e-series/review-wave44.md)

Use `SymmetricMatrix[False]` for a real square with equal entries
across the diagonal. Use `HermitianMatrix[False]` for complex
entries related by conjugation. Each owns n(n+1)/2 values.
The boolean parameter selects upper storage when true and lower
storage when false. Lower is the default. Rows appear in increasing
order with the diagonal included.

| Order 3 | First row | Second row | Third row |
|---|---|---|---|
| Lower | 00 | 10, 11 | 20, 21, 22 |
| Upper | 00, 01, 02 | 11, 12 | 22 |

```mojo
from datastructures import SymmetricMatrix


def main() raises:
    var packed: List[Float64] = [4, -1, 2, 3, 0, 5]
    var a = SymmetricMatrix[True](3, packed)
    var x: List[Float64] = [1, 2, 3]
    print(a.matvec[4](x))  # [8.0, 5.0, 17.0]
```

## Reading and writing

Construct from n alone for zeros or from n and an exact-length
span of finite packed values. Use `Float64` for the real matrix
and `std.complex.ComplexFloat64` for the Hermitian matrix.
`SymmetricMatrix[upper].from_dense(view)` checks a square
[MatrixView](dense-matrix.md) for exact equality of reflected
entries and copies its values. This includes transposed views
and negative strides. All constructors accept order zero.

`a[i, j]` returns the numeric value. `a.set(i, j, v)` sets the
pair through either coordinate, using zero-based indices.
For a Hermitian matrix the mirrored entry becomes the complex
conjugate. Diagonal writes require a zero imaginary component.
A failed write leaves the matrix unchanged.

`rows()` and `cols()` both return n. `stored_count()` counts
stored entries including zeros. `values()` lends the packed
values until a mutation or move. `to_dense()` returns an
independent row-major list. Copies of matrices are independent.

Construction, copying and dense expansion require O(n²+1) time
and space. Shape, element access and lending the stored values
take O(1).

## Real operations

- `a.matvec[width](x)` returns an owned n-vector. Each output
  starts at positive zero and accumulates fused products in
  increasing column order. Off-diagonal entries contribute to
  two different outputs. Time is O(n²+1) with constant scratch
  and n output cells.
- `a.rank_one_update[width](alpha, x)` adds αxxᵀ. For a pair
  (i,j) multiply α by the component with the lower index, then
  combine the product and the other component with the old entry
  using a fused multiply-add. The matrix changes only when all
  results are finite. The update takes O(n²+1) time and packed
  scratch space. A zero scale only validates the inputs.

Choose 1, 2, 4 or 8 lanes. The default is scalar. Both operations
borrow a finite vector of length n. Use `--fp-mode contract=off`
for the tested evaluation order. The empty product is empty and
a valid update of order zero leaves the matrix empty.

## Errors

Use `MatrixError` from the dense API. Negative or unrepresentable
sizes give `invalid_shape`. A wrong packed length gives
`storage_bounds`. Out-of-range coordinates give `index_out_of_bounds`.
Wrong shapes give `incompatible_shapes`. Unequal mirror entries
or a nonreal Hermitian diagonal give `asymmetric`. Invalid numeric
inputs give `nonfinite_input` and nonfinite computations give
`arithmetic_failure`.
