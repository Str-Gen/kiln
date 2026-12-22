# Dense matrix operations

Use the [Mojo module](../src/datastructures/dense_matrix.mojo) through
`pixi run example-dense-matrix` and [the native tests](../tests/test_dense_matrix.mojo)
through `pixi run test-dense-matrix`. The pinned stdlib supplies
`Span`, `List`, binary GCD and scalar and vector arithmetic.
No corresponding dense matrix operations were identified in its
collection, algorithm or math modules. Use binary64 with gradual
underflow, round to nearest with ties to even, explicit fused
updates and `--fp-mode contract=off` for the numerical algorithms.
Failures use `MatrixError`.

Run the [driver](../benchmarks/dense_matrix.mojo) by the
[standalone package procedure](horizon.md#verification-method).
The tables report median ns per operation (MAD) over seven batches
following two warmups on CPU 3. Generate inputs outside timing.
Check complete outputs before timing. Include output allocation,
validation and disposal where applicable. See the [uBLAS protocol](references.md#c45--borrowed-matrices)
for separate comparison programs and matched input ranges.

## C45 · Borrowed matrix views

`MatrixView(data, rows, cols, offset=0, row_stride=..., col_stride=1)`
wraps a typed span. Row stride defaults to the width. Denote the
two strides, in elements, by r,c. Logical (i,j) addresses

    offset + i r + j c,   0 ≤ i < rows,   0 ≤ j < cols.

Require nonnegative dimensions. Either may be zero. Empty matrices
may start at any position from zero through the storage length.
Unused strides normalize to zero. Read dimensions and signed
strides via `rows()`, `cols()`, `row_stride()` and `col_stride()`.
The subscript checks both indices and borrows one element, even
for a move-only type. Empty views reject every access.

### Bounds and alias proof

A nonempty view must start at a valid cell. For the row axis,
divide available space in the direction of travel by rows−1
before comparing a signed step. Avoid negating Int.min. Deduct
the row extent from the appropriate side before testing the column
axis. This proves both extrema and every intermediate product and
sum fit. After these checks, active strides have representable
absolute values. A zero stride cannot advance a nonsingleton axis.

Reject any two distinct cells that map to the same location.
For two active axes and nonzero strides the equation Δi r = −Δj c
has smallest nonzero absolute displacements |c|/g and |r|/g for
g=gcd(|r|,|c|). A collision exists exactly when both displacements
are smaller than their respective counts. Skip GCD when one step
already exceeds the opposite extent. Otherwise put the operand
with fewer trailing zeros first. The pinned binary GCD then has
an odd first operand after stripping the common factor. Removing
all powers of two from the other and halving the difference of
two odd numbers at least halves the sum each iteration. Hence
construction uses O(log(len(data)+2)) word operations at worst,
bounded by fixed integer width.

`transpose()` exchanges axes. `slice(row,col,rows,cols,row_step=1,col_step=1)`
validates each logical axis independently by the same endpoint
test. A zero count permits a start through one past the parent
extent. Reject zero steps over multiple indices. An injective
selection preserves injectivity. A composed active stride is the
difference between two valid physical indices, so it fits. All
queries, copies and derived views use O(1) time and space and
copy no elements. No operation reallocates the storage. The origin
and mutability follow the span. Keep backing storage stable.
Distinct views may overlap and see each other's writes.

### Checks

Compare padded 0…9 by 0…11 matrices against direct stdlib span
slices with padding 0…4. Check guards after transposed writes.
Enumerate 2,025 shapes and stride pairs with both counts 1…5,
both strides −4…4 and offset 16 in 33 cells. Use a list of visited
indices to decide bounds and overlap. Additional cases include
interleaved cells with overlapping row extents, negative steps,
nested slices, move-only elements, owned strings and Int extrema.
Separate compile probes reject mutating an immutable view, escaping
a local list and using a transpose after the backing list grows.

Both hosts matched all 1,504,210 lines in the [uBLAS comparison](references.md#c45--borrowed-matrices).
Construction including the access checks and layout validation
cost more than building the uBLAS slice at every measured size.
The native full traversals of prepared views had lower medians
in all 15 traversal groups per host. A decimated view visits fewer
cells. These are whole-pass times and give no evidence for layout
validation on the external side beyond the matched mappings.

| Fixture | Intel native | Intel Boost | AMD native | AMD Boost |
|---|---:|---:|---:|---:|
| Build, n=1 | 34.4 (0.11) | 4.28 (0.0025) | 10.1 (0.0024) | 4.03 (0.0031) |
| Rows, n=1 | 4.3 (0.01) | 8.41 (0.0044) | 1.51 (0.0098) | 8.39 (0.029) |
| Build, n=512 | 12.5 (0.0071) | 4.28 (0.002) | 10.7 (0.0068) | 4.03 (0.0024) |
| Rows, n=512 | 6.86e+04 (12) | 5.44e+05 (8.1e+02) | 6.57e+04 (34) | 5.28e+05 (1.6e+03) |
| Transpose, n=512 | 6.92e+04 (10) | 5.6e+05 (6.8e+03) | 7.78e+04 (65) | 5.29e+05 (1e+03) |
| Decimated, n=512 | 1.25e+04 (3.6) | 9.14e+04 (6.1e+02) | 1.43e+04 (22) | 8.98e+04 (30) |
