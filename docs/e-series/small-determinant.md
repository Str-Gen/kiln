# Small fixed determinants

E011 adds `small_determinant[Policy](matrix)` for square MatrixRead dimensions
1–4 with matching policy coordinate type. The existing dynamic LU factorization
supplies solves; here the determinant is computed directly, including zero on
singular exact inputs. The result is a scalar with no retained matrix references
or input mutation. Compile-time shape/type constraints and checked intermediate
policy arithmetic are part of the contract.

Read each coordinate once into a fixed snapshot. Enumerate permutations of
columns by swapping one selected column into the next row position. A swap
changes permutation parity unless it exchanges a position with itself. Restore
the column order after each recursive branch. The accumulated product is the
product of the selected prefix coordinates, and its final sign is the parity.
Summing the complete leaves gives the signed determinant expansion. There are
at most n! leaves and O(n!) tree edges, each with constant arithmetic and
swap work. O(n²+n!) operations, O(n²+n) fixed scratch including the read
snapshot and recursion depth. The bound n<=4 makes specialization finite.

`ExactInt64Determinant` returns signed-128-bit results for signed-64-bit inputs.
Check products using unsigned magnitudes (including the signed minimum) and
the appropriate positive or negative representable limit. Two signed-64-bit
factors always fit the signed-128-bit domain; a guarded direct product handles
this common case. Check addition/subtraction before forming the result,
including subtracting the signed minimum. A nonrepresentable intermediate term
or partial result raises even if a later cancellation could fit. The checked
Float64 policy accepts finite coordinates and finite rounded intermediate
products/sums. Validation disables contraction. The policy trait separates
coordinate and arithmetic types, and requires zero/one and signed product
accumulation operations. Source and arithmetic errors propagate.

The native tests exhaust small 2x2 integer entries, compare 3x3 with a direct
minor formula, use 4x4 triangular and row-swap fixtures, exercise strided and
row/column deletion sources, signed-128 minima, product and sum overflow,
float cancellation, underflow, nonfinite and overflowing inputs.

Reference: [Boost.QVM mat_operations.hpp](https://github.com/boostorg/qvm/blob/2e574dd16f812b99423ad20fa72b3738ff053390/include/boost/qvm/mat_operations.hpp)
and `detail/determinant_impl.hpp`, Boost Software License 1.0, [pinned sources](fixed-vector.md).
The pinned QVM 1x1 determinant instantiation failed in its recursive
implementation, so compare n=2,3,4; native 1x1 is checked separately. For
seed 0–255 and flat coordinate k, set value `(seed*(k+3)+k*k*7)%13-6`.
Compare signed-64-bit determinant and Float64 determinant of each matrix
scaled by one quarter, emitting (n,seed,integer,scaled-back floating result).
The exact dyadic domain and contraction-off flags preserve the matched
outputs. Mac arm64 matched all 768 records, SHA-256
`4f090bdeebe1787f1010b32c814a6d0ef8b97efa0e304c7216fdf38b41402598`.
Three separate compiles rejected rectangular, oversized and incompatible
coordinate types. AMD verification pending.

`benchmarks/small_determinant.mojo` uses the 256 matrices above for n=2,3,4,
4096 operations per sample, cyclic input indices, consumed determinant sum,
construction excluded, one thread, two warmups and seven samples. Input
storage 256*n*n*8 bytes plus container overhead and fixed O(n²+n) scratch.
Use native `-O3 --fp-mode contract=off` and C++17 `-O3 -DNDEBUG -ffp-contract=off`.
The original scalar recursion gave Mac medians 223, 565 and 1394 ns. Retaining
the same permutation order and intermediate checks, specialize recursion
level and sign and use the exact signed-64 product guard above. All native
contracts and reference trace still passed; matched checksums across baseline,
updated native and Boost panels. On Apple M2 Pro, Mojo 1.3.0 and Apple clang 21,
updated native medians 9.52, 51.51 and 237.30 ns; Boost 3.49, 15.54 and 34.04 ns.
The original native benchmark and source are retained in ignored evidence.
The reference uses signed-64-bit arithmetic on this representable domain.
Measurements are preliminary on one architecture under ordinary load; AMD
replay is required before general performance conclusions.
