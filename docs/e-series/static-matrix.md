# Statically validated strided matrix adapters

E009 adds `StaticMatrixView[rows,cols,row_stride=...,col_stride=...,offset=...]`
over a fixed Array with inferred length and origin. Unlike the pre-existing
dynamic MatrixView, shape, physical strides, offset and backing length are
compile-time facts. Validate the entire affine layout during specialization,
including bounds and internal aliases, so construction cannot fail at runtime
and the descriptor has no runtime shape or stride state. Reuse dense_matrix
`_fits` and `_shared_cell` logic during constant evaluation, with guards before
multiplication. Normalize unused strides to zero. Reject nonpositive shapes,
out-of-storage cells, overlapping addresses and unrepresentable strides at
compile time. Use signed element strides and checked coordinate access, no
allocation or copying to construct. O(1) descriptor and coordinate access
plus element-copy cost for trait reads. Mutable references alias the array;
keep backing storage stable while borrowed. The fixed MatrixRead specialization
integrates with E008 transforms. Test padded, reversed, column-major, singleton,
string and extreme inactive strides, direct physical index model and overlapping
semantics against native dynamic MatrixView. External Boost.QVM custom matrix
traits provide same valid affine layout access and writes.

The compile-time bound proof is the same as the existing MatrixView layout
check. Check the row extent before multiplication, then the column extent
inside the remaining physical interval. The smallest collision between two
nonzero strides has logical row and column separations |c|/gcd and |r|/gcd;
reject when both fit the logical rectangle. A zero stride on an active axis
is a collision. Compile-time validation needs O(log(storage length + 2))
word operations and constant space. Runtime indexing therefore cannot
form an overflowing physical index for valid logical coordinates.

Reference: [Boost.QVM mat_traits.hpp](https://github.com/boostorg/qvm/blob/2e574dd16f812b99423ad20fa72b3738ff053390/include/boost/qvm/mat_traits.hpp),
Boost Software License 1.0, [pinned sources](fixed-vector.md). A custom
external QVM trait adapts a borrowed std::array of 32 signed-64-bit cells
with compile-time affine address formula. Compare layouts (rows,cols,row
stride,col stride,offset) (3,4,5,1,1), (3,4,1,5,1), (2,3,-5,2,10) and
(3,2,2,-7,8). For round 0–127, initialize physical cell i to i-round,
read each logical cell and add `round*3+row*7+col` through the trait, then
emit all backing cells with layout, round and physical index. Mac arm64
matched all 16384 lines, SHA-256
`9dedfd65b74dd30f06f5769bd835b4de3a015f0e014b73256e1e9917e31d3101`.
Five separate compiles rejected empty shape, active Int.min stride, negative
offset, overlapping cells and out-of-storage extents. AMD pending.

`benchmarks/static_matrix.mojo` uses the same four layouts and a 32-cell
array filled by `i-3`. Compare checked fixed MatrixRead coordinate access,
existing dynamic MatrixView access and QVM trait access on valid coordinates.
Cycle logical row-major indices for 65536 reads per sample, consume the sum,
exclude construction, one thread, two warmups and seven samples. Storage 256
bytes, constant-size descriptors and scratch. Native `-O3 --fp-mode contract=off`
and C++17 `-O3 -DNDEBUG -ffp-contract=off` on Apple M2 Pro, Mojo 1.3.0 and
Apple clang 21 produced identical checksums for 56 native and 28 reference
rows. Fixed medians 6.07, 4.46, 5.37, 4.23 ns; dynamic 6.32, 4.56, 2.96,
4.10 ns; Boost 6.68, 2.67, 3.36, 2.23 ns. Preliminary under shared load;
no speedup claim.
