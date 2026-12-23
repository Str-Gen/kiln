# Writable fixed-shape row/column deletion views

E010 replaces the original writable submatrix/transpose assignment because
MatrixView.slice and transpose already supply that capability. The distinct
Boost.QVM operation `del_row`, `del_col` and `del_row_col` removes a selected
interior axis coordinate, which generally cannot be represented by a single
constant affine stride. `MinorMatrixView[source_rows,source_cols,drop_row,
drop_col](source)` adapts a checked MatrixView, validating expected source
shape at runtime and deletion indices/result shape at compile time. Use -1
for an unchanged axis, require at least one deletion and positive result
shape. Logical row i maps to i+1 when i>=drop_row, else i; analogous column.
The mapping is injective, so coordinates remain distinct and writes preserve
source alias semantics. O(1) construction, descriptor, access; no element
copies until read, no allocation. Runtime invalid coordinates or source shape
raise, leave backing data unchanged. Integrate with MatrixRead transforms.
Compare every deletion choice on 3x4 and reversed strides against direct
coordinates and write effects. Boost.QVM deletion view comparison on ordinary
fixed matrix layouts, with compile-time invalid cases checked separately.

Reference: [Boost.QVM map_mat_mat.hpp](https://github.com/boostorg/qvm/blob/2e574dd16f812b99423ad20fa72b3738ff053390/include/boost/qvm/map_mat_mat.hpp),
Boost Software License 1.0, [pinned sources](fixed-vector.md). QVM fixed
`mat<Int64,3,4>` adapters use `del_row`, `del_col` and `del_row_col` (with the
corresponding trait access). For all 19 deletion choices, and round 0–127,
initialize source cell (i,j) to `i*4+j-round`, add `100+i*7+j` to every logical
minor coordinate via the view, then emit the complete backing matrix with
choice, round, row and column. The exact backing-array trace matched all
29184 records on Mac arm64, SHA-256
`fb1cdd71a4552ca9439d0425aeb932e2ee5d5af6753a8fd6bcced815025d7391`.
Five separate compiles rejected invalid row, column, negative deletion index,
no deletion and empty result. Native tests also exercise reversed underlying
strides and runtime mismatch. AMD verification pending.

`benchmarks/minor_matrix.mojo` compares valid coordinate reads of a 3x4 matrix
with row 1 deleted, column 2 deleted and both deleted. Initialize source to
`i*4+j-3`, cycle logical row-major coordinates for 65536 reads, consume their
sum. One thread, two warmups, seven samples, construction excluded, 96-byte
backing array and constant descriptor/scratch. Native `-O3 --fp-mode contract=off`
and C++17 `-O3 -DNDEBUG -ffp-contract=off` on Apple M2 Pro, Mojo 1.3.0 and
Apple clang 21 produced identical checksums for all 21 rows. Native medians
3.95, 5.10 and 2.14 ns; QVM 2.48, 3.71 and 3.69 ns. Preliminary under shared
load, with differing runtime error policies. No speedup claim.
