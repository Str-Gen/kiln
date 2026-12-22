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

## C46 · Dense matrix multiplication

`matmul_scalar(a,b)` and `matmul[width](a,b)` multiply m×k by k×n
Float64 views and return an independent flat row-major list. Inputs
can overlap, including A and its transpose. The compiler access
annotations specify read-only element access for both arguments.
Require matching inner dimensions and a representable output byte
count. For empty output skip element checks. Otherwise require
finite inputs and reject nonfinite results. Zero inner dimension
gives mn positive zeros. No operation changes the inputs or exposes
partially filled output. As with other list allocations, the caller
needs enough memory for the result.

The scalar reference visits each output cell, starting at +0 and
applying fused multiply-add in increasing inner index order. This
is the direct product in CLRS, fourth edition, §4.1. Preserve that
order even for cancellation. With normal operations and kε<1,
the usual product-of-rounding-factors expansion gives error at most
kε/(1−kε) times the sum of absolute products, with ε=2⁻⁵³.
Underflow requires an additional absolute error allowance.
Large cancellation can make relative error arbitrarily large. For
example the row [2⁵³,1,−2⁵³] times a column of ones returns zero.

Tile the inner dimension and output columns in groups of 32. For
each right-hand panel borrow contiguous rows directly, even with
a negative row stride. For other column strides pack only that
panel into 1,024 stack values. After processing the first p inner
terms each output holds precisely the scalar prefix through p.
Each new panel continues that reduction in the same order. No
partial dot products are regrouped. `matmul` defaults to the blocked
scalar path with width one.

Widths 2, 4 and 8 process independent output columns. Accumulate
up to four rows by two vectors at a time in registers, handling
residual rows individually. The last columns use one full vector,
narrower complete vectors and finally at most one scalar column.
All pointer loads and stores stay within a live panel row or a
fresh output row. Their start plus lane count never exceeds the
row's end. No alignment beyond element alignment is required.

All variants take O(1+mn(k+1)) worst-case time. Validation scans
mk+kn+mn entries for nonempty output. Store 8mn output bytes.
The blocked path uses at most 8,192 bytes of panel storage and a
fixed number of scalar and vector temporaries. There is no full
transpose or persistent packing allocation.

Tests compare all widths to independent integer dot products with
dyadic inputs, including zero dimensions, reversal and transposition.
For five row counts and widths of 1…37 columns, use non-dyadic
observations, deliberately offset starts, padding, reverse rows
and reverse columns. Compare every bit against the direct path.
Other checks cover fused residuals, cancellation across three panels,
overflow in a vector lane, invalid shapes, validation priority,
nonfinite arguments, aliasing and ownership. Compile probes also
check invalid width 3 and repeat C45's lifetime cases.

Both CPUs matched all 615,700 [uBLAS lines](references.md#c46--dense-multiplication).
Over 30 groups on each, the direct triple loop beat the blocked
scalar code in five, including the 3×3 square. Widths 2, 4 and 8
each had lower medians than blocked scalar in 28 groups per CPU.
The width-8 exceptions were the smallest square and its transposed
right operand. For a 256×256 square the width-2 and width-4 medians
were 2.72 ms and 2.06 ms on Intel and 1.13 ms and 0.655 ms on AMD.
Validation alone took 129,350 ns (108) and 62,720 ns (70) respectively.

Earlier width-8 code left all sub-vector tails to a scalar loop.
In an AMD exploratory run, 31×31 and 63×63 squares took 4,299 ns
and 20,120 ns. Finishing with narrower vectors reduced those times.
Here are final whole-call results with tails, packing and validation.

| Fixture | Intel blocked | Intel width 8 | AMD blocked | AMD width 8 |
|---|---:|---:|---:|---:|
| Square 3 | 86.8 (0.54) | 97.8 (0.32) | 41 (0.31) | 48 (0.078) |
| Square 31 | 2.21e+04 (4.1) | 5.49e+03 (11) | 7.51e+03 (3.6) | 2.17e+03 (2.5) |
| Square 63 | 1.8e+05 (5.1e+02) | 3.7e+04 (1.6e+02) | 5.96e+04 (2.4e+02) | 1.13e+04 (5) |
| Wide 256 | 4.07e+06 (3.6e+03) | 7.09e+05 (4.4e+03) | 1.37e+06 (2.2e+03) | 1.86e+05 (1.9e+03) |
| Transposed 256 | 8.28e+06 (3.1e+03) | 1.87e+06 (1.2e+03) | 3.56e+06 (1.1e+04) | 4.46e+05 (7.9e+03) |
| Square 256 | 1.16e+07 (3.7e+03) | 2.05e+06 (3.5e+03) | 4.35e+06 (3.1e+05) | 4.82e+05 (6.4e+02) |

The measured uBLAS blocked adapter was slower than blocked scalar
throughout this set. These are results for the checked, dyadic
workloads and this specific panel algorithm. Large Intel runs show
substantial spread.

| Fixture | Intel blocked | Intel uBLAS | AMD blocked | AMD uBLAS |
|---|---:|---:|---:|---:|
| Square 3 | 86.8 (0.54) | 676 (1.2) | 41 (0.31) | 309 (0.96) |
| Square 31 | 2.21e+04 (4.1) | 3.15e+05 (2.7e+02) | 7.51e+03 (3.6) | 1.25e+05 (1.4e+02) |
| Transposed 256 | 8.28e+06 (3.1e+03) | 1.66e+08 (1e+05) | 3.56e+06 (1.1e+04) | 6.69e+07 (1.8e+04) |
| Square 256 | 1.16e+07 (3.7e+03) | 1.41e+08 (2.5e+07) | 4.35e+06 (3.1e+05) | 6.69e+07 (4.3e+04) |

## C47 · Triangular systems

`triangular_solve(a,rhs,upper=False,unit_diagonal=False)` accepts
a square Float64 view and an equal-length right side. Both are
read-only and may overlap. The owned result has n entries. The
zero-order system gives an empty list. Validate the shape, right
side and active triangle in that order. Require finite values
where read. Ignore the other half and all diagonal entries when
using an implicit unit diagonal. Either sign of a stored zero
on the diagonal causes `singular_pivot(i)` at zero-based index i.
Check rows from the top, even for an upper system.

Use the triangular substitutions of CLRS, fourth edition, §28.1.
At step t the first t components in solve order are final. In
a lower system row i=t has no unknown to the right of i. Subtract
the known contributions in increasing order with fused updates,
then divide by the diagonal unless it is implicitly one. This
satisfies row i in exact arithmetic without changing an earlier
solution component. For an upper system reverse both the rows
and the known columns. A nonzero diagonal makes each step unique.
The two loops perform n(n−1)/2 updates and at most n divisions.
Worst-case time is O(n²+1), with n output values and constant
scratch. The internal substitution mutates only a private copy
of the right side. Nonfinite solutions raise `arithmetic_failure`
and leave no partial output. A nonzero pivot can be arbitrarily
small. There is no condition estimate or automatic rescaling.

Tests construct dyadic solutions and independent right sides
for all four configurations at orders 0…33 and additional systems
through 128. Use NaNs in ignored entries, transpose the views,
check complete residuals and preserve inputs. A small non-dyadic
system allows 10⁻¹⁵ times |bᵢ|+Σ|aᵢⱼxⱼ| in each residual to
cover three rounded updates and the independent residual sum.
Test every zero pivot position at n=5, an aliased right side,
and the smallest subnormal pivot with both finite and overflowing
solutions.

Both hosts matched all 31,150 [uBLAS lines](references.md#c47--triangular-solves)
including 110 singular cases. The native solver had lower medians
in the 20 groups of order 7 or greater on each host. At order 1
the uBLAS adapter was competitive or faster. For a stored lower
diagonal at order 1,025 validation alone took 539,763 ns (974)
on Intel and 212,345 ns (546) on AMD. It is included in complete
solve timings below.

| Fixture | Intel native | Intel Boost | AMD native | AMD Boost |
|---|---:|---:|---:|---:|
| Upper 1 | 25.8 (0.26) | 19.9 (0.014) | 21.5 (0.0046) | 10.2 (0.0024) |
| Lower 7 | 97.7 (1.3) | 263 (0.1) | 66.2 (0.15) | 110 (0.22) |
| Unit lower 129 | 1.79e+04 (8.1) | 7.74e+04 (1.1e+03) | 7.75e+03 (5.5) | 2.61e+04 (1.9) |
| Upper 512 | 3.46e+05 (1.1e+04) | 1.22e+06 (5.6e+03) | 1.45e+05 (3.1e+02) | 4.79e+05 (3.8e+02) |
| Lower 1,025 | 1.39e+06 (2.7e+03) | 4.87e+06 (2e+04) | 5.77e+05 (2.6e+02) | 1.94e+06 (4.3e+03) |
| Unit upper 1,025 | 1.41e+06 (2.3e+04) | 4.84e+06 (1.4e+04) | 5.8e+05 (3.4e+02) | 1.63e+06 (2.2e+03) |
