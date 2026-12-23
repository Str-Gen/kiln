# Fixed-shape row and column vector transformations

E008 defines `MatrixRead` for positive compile-time row/column counts and
checked value-coordinate reads. `ArrayMatrixView` borrows a rectangular nested
Array in O(1) time and descriptor space, preserves origin and mutability, and
provides checked O(1) coordinate access (plus value-copy cost for `read`).
Copies alias the same backing storage; keep the array alive and stable.
Empty shapes fail compilation. The existing dynamic MatrixView offers flexible
runtime dimensions/strides; this adapter gives independent shape constraints
and a trait-based fixed-size algebra interface.

`matrix_vector_product[Policy](matrix, vector)` returns a fixed array of
length rows and requires vector dimension equal to cols.
`vector_matrix_product[Policy](vector, matrix)` returns a fixed array of
length cols and requires vector dimension equal to rows. Both accept any
matching MatrixRead and VectorRead implementations. Use increasing coordinate
order for each dot product. The output owns its values and retains no input
references. Source/policy errors propagate without mutating inputs. O(rows*cols)
coordinate reads, multiplications and additions, O(rows) or O(cols) output
space and one accumulator per output, excluding element/policy costs.

`DotProductPolicy` defines an associated input/output coordinate type, a zero
accumulator and an ordered accumulate operation. The default `ExactInt64Dot`
uses exact signed-128-bit products of signed-64-bit inputs, checks each
partial sum against the signed-128-bit range before addition and raises when
an intermediate sum is unrepresentable, including sums that might later
cancel. `CheckedFloat64Dot` requires finite inputs, products and partial sums;
rounded arithmetic and underflow follow the selected floating behavior.
Validation disables contraction. Custom policies must maintain their own
arithmetic contract and zero identity. Native tests exercise a custom matrix
and arithmetic policy, rectangular independent dot products, shape mismatch,
positive and negative overflow, nonfinite inputs and underflow.

Reference: [Boost.QVM vec_mat_operations.hpp](https://github.com/boostorg/qvm/blob/2e574dd16f812b99423ad20fa72b3738ff053390/include/boost/qvm/vec_mat_operations.hpp),
Boost Software License 1.0, [pinned sources](fixed-vector.md). QVM's pinned
`mat_traits_array.hpp` rectangular std::array specialization reports its inner
extent as rows and outer extent as cols, so the initial direct rectangular-array
comparison failed to resolve the expected shape. Use QVM's `mat<T,2,3>` and
std::array vectors to compare matched layout and arithmetic instead. No
upstream code was changed.

For seed 0–255, matrix entry (i,j) is `3*i-j+seed%5`, column j is `seed-7*j`,
row i is `3*i-seed`. Compare both orientations in signed-64-bit arithmetic
and exactly representable Float64 with each input divided by four. Emit seed,
orientation (0 for column, 1 for row), output index, signed result and floating
result multiplied by 16 and converted to signed integer. All 1280 Mac arm64
records matched, SHA-256
`86a791f60e93543f95fa50ef3c4efac767edf3c7109b0b292b6fc992a9251cec`.
Three separate compiles rejected empty matrix, shape mismatch and incompatible
coordinate policy. AMD verification pending.

`benchmarks/vector_matrix.mojo` uses the same integer fixtures indexed by
seed at sizes 64, 4096 and 65536. Separate construction, 65536 operations per
sample for each orientation, consume sum of all result coordinates, two
warmups, seven samples, single thread. Input storage 88n bytes plus container
overhead and fixed output/accumulator scratch. Native `-O3 --fp-mode contract=off`
and C++17 `-O3 -DNDEBUG -ffp-contract=off` on Apple M2 Pro, Mojo 1.3.0 and Apple
clang 21 produced identical checksums for 42 native and 42 reference rows.
At 65536 cases the native medians were 17.56 and 15.85 ns, Boost 4.63 and 3.70 ns
for column and row respectively. The native checked wide accumulation has a
broader domain than the reference. Preliminary timings under shared load;
no speedup claim.
