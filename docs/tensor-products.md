# Tensor products

[Examples](../examples/tensor_contraction.mojo) · [Implementation](../src/datastructures/tensor_product.mojo) · [Review and timings](e-series/review-wave45.md)

The functions borrow read-only `Float64` views and return a new,
row-major `MultiArray`. Inputs can overlap. Use zero-based axis numbers
and keep the same relative order among surviving axes.

| Operation | Shape rule |
|---|---|
| [`tensor_outer(a,b)`](../examples/tensor_outer.mojo) | Concatenate both shapes. Multiply one value from each view. |
| [`tensor_times_vector(a,i,x)`](../examples/tensor_vector.mojo) | Remove axis i. Its length must equal `len(x)`. |
| [`tensor_times_matrix(a,i,m)`](../examples/tensor_matrix.mojo) | Replace axis i by the row count of m. Its old length must equal the column count. Signed matrix strides are supported. |
| [`tensor_contract(a,b,left,right)`](../examples/tensor_contraction.mojo) | Pair axes by position in two equal-length `Array[Int,k]` values. Keep unpaired axes from a, then b. |

For instance, contracting shapes `[2,3,4]` and `[4,3,5]` over
`[1,2]` and `[1,0]` returns `[2,5]`. Each output sums twelve terms,
advancing the length-four axis fastest. The last listed pair always
changes fastest. Pair at least one axis, no more than either rank.
A fully contracted result, including a vector dot product, has shape
`[1]`. Use the outer product for zero shared axes.

Each sum starts at positive zero and applies one fused multiply-add
per term in order. A zero-length sum returns positive zero. Empty
outputs and empty sums read no input values. Specify a compile-time
width of 1 (default), 2, 4, 8 or 16, as in `tensor_contract[4]`.
This groups independent outputs and preserves the reduction order.
Short remainders use the scalar path.

## Errors and work

`TensorError` reports `invalid_axis`, `duplicate_axis` or
`incompatible_shapes` before any products. `size_overflow` rejects
an unrepresentable layout or byte count. For the first failing
row-major output, any nonfinite factor in its terms gives
`nonfinite_input`. With finite factors an unrepresentable result
gives `arithmetic_failure`. No partial result escapes.

For fixed ranks, n outputs and t terms per output, allow
O(1 + n(t+1)) work and storage for the result plus scratch linear
in the sum of the ranks. The outer product uses t = 1. This API
covers real dense and strided operands. It does not convert sparse
inputs or optimize a sequence of contractions.
