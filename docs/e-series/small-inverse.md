# Checked small fixed inverse

E012 adds `small_inverse(matrix, relative_pivot_tolerance=0)` for a square
Float64 MatrixRead with compile-time size 1–4. Return an owned nested fixed
array with row-major logical indexing. The existing dynamic LUFactorization
supplies solves; this operation directly produces a checked fixed inverse
using Gauss–Jordan elimination. It does not modify inputs or retain borrowed
storage. Incorrect shape or coordinate type fails compilation. Runtime errors
cover source read failure, nonfinite input, invalid tolerance, zero rows or
pivots, near-singular pivot at a caller-selected positive relative tolerance,
and nonfinite intermediate arithmetic. Tolerance must be finite in [0,1).

Construct the augmented matrix [A|I] and original maximum magnitude of each
row. For each column choose a pivot among the remaining rows using the ratio
of pivot magnitude to original row scale (break rounded ratio ties by larger
pivot magnitude). Swap the augmented rows and their scales, normalize the
pivot row, then eliminate that coordinate from every other row. A zero pivot
always fails; a positive tolerance additionally rejects a scaled pivot at or
below the tolerance. Earlier pivot columns remain identity columns. The
augmented matrix represents the applied elementary row operations, so after
elimination of all columns the right block is the inverse in exact arithmetic.
Floating-point roundoff, especially cancellation and poor conditioning, can
increase residual errors. The operation checks finite products and differences
and normalization results, and validation disables contraction. It can reject
unrepresentable intermediates even if a mathematically equivalent formulation
would avoid them. The default zero relative tolerance admits all nonzero
computed pivots; callers may select a positive threshold. O(n³) arithmetic and
O(n²) fixed result/temporary storage. No heap-backed algorithm state.

Native tests compare 2x2 explicit inverse, a 1x1 reciprocal, a permutation
matrix, 32 diagonally dominant 4x4 matrices, two-sided identity reconstruction
and existing LU solves with absolute tolerance 1e-12. Additional tests use
extreme diagonal scaling, singular and near-singular matrices, invalid
tolerances, nonfinite coordinates and reciprocal overflow. The pinned stdlib
has no corresponding checked fixed inverse API.

Reference: [Boost.QVM mat_operations.hpp](https://github.com/boostorg/qvm/blob/2e574dd16f812b99423ad20fa72b3738ff053390/include/boost/qvm/mat_operations.hpp),
Boost Software License 1.0, [pinned sources](fixed-vector.md). QVM inverse
comparison uses n=2,3,4 because its pinned 1x1 determinant instantiation failed
in E011; native 1x1 remains covered independently. For seed 0–127, set flat
entry k to `(seed*(k+3)+k*k*7)%7-3` and add 16 to each diagonal. All matrices
are strictly diagonally dominant. Emit (n,seed,row,col,value) for each inverse
entry. Require identical keys, finite values and absolute error <=
1e-12 + 1e-12*abs(reference), declared before execution. Mac arm64: all 3712
records passed, maximum absolute error 1.39e-17. Raw native and Boost SHA-256
`ecad22459bdbb7eaabcfaa2c3896587f80749f7da4c3a84aec3b2eba1ae6a7ac` and
`acfb528a198ceebcdb93b6e018ee5cfaa52f94d7593ab60b81f15fbebe0a4419`.
Three separate compiles rejected rectangular, oversized and incompatible
types. AMD verification pending.

`benchmarks/small_inverse.mojo` uses the same matrix formula at seeds 0–255,
4096 operations per sample and cyclic input indices; consume all inverse
coordinates in row-major order. Two warmups, seven samples, one thread,
construction excluded, input storage 256*n*n*8 bytes plus container overhead
and O(n²) fixed scratch. Native `-O3 --fp-mode contract=off` and C++17
`-O3 -DNDEBUG -ffp-contract=off` on Apple M2 Pro, Mojo 1.3.0 and Apple clang 21.
Checksum tolerance declared before execution: 1e-9 + 1e-12*abs(reference).
All 21 matched checksums passed, maximum absolute error 2.27e-13. Native medians
66.41, 203.86, 151.86 ns; Boost 6.00, 17.77, 57.23 ns. The QVM comparison uses
a determinant/adjugate implementation and different error policy. Preliminary
under shared load; no speedup claim.
