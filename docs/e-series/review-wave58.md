# E229–E232 · Complex sparse products

[API](../complex-sparse.md) · [Panel](../references.md#boostublas-complex-sparse-products) · [Driver](../../benchmarks/complex_sparse.mojo)

## Construction and products

Assemble real and imaginary entries into independent real compressed
rows. Merge their sorted columns. Equal indices advance both cursors.
A missing component contributes zero. The union of the two sets of
nonzero coordinates is exactly the required support. Each input
coordinate consumes at most one position in either real input.

A forward lane accumulates ac−bd and ad+bc for (a+bi)(c+di).
Only complete blocks enter the SIMD loop. A scalar tail stays in the
current row. The adjoint scatters a conjugated product once per stored
entry. The output is freshly zeroed, so no dense transpose is required.

For every stored a(i,j), visit row j of B. This enumerates each
contribution to (AB)(i,k) once. A preliminary sum of row lengths
bounds the allocation before producing triples. The same constructor
coalesces repeated positions. This permits sparse outputs with very
large column indices but can require substantial temporary storage.

## Checks

All 129,858 fields matched Boost.uBLAS and independent dense products
on small integer components. This comparison checks the mathematical
operations in an exact domain. General floating inputs can differ in
rounding order. Native tests include cancellation through 10⁴⁰,
rectangular products, empty axes, overflowing arithmetic and output
lengths, Hermitian duality and all scalar tails at four widths.
Two compile probes reject width 16 and a view used after replacement.

## Timing

Median microseconds at order 4,099, AMD Threadripper PRO 9955WX, CPU 3.
Three processes, two warmups and seven timed samples each. Contraction
disabled. All 1,890 checksums matched across five sizes, Boost and two
native builds. The first input has at most nine entries per row and
the second at most two.

| Work | Boost | Kiln |
|---|---:|---:|
| Assemble ordered coordinates | 40.26 | 457.00 |
| Ax, width one | 27.22 | 25.49 |
| Aᴴx | 10563.35 | 32.65 |
| AB | 516.92 | 769.55 |

The Boost builder uses ordered insertion into a reserved matrix.
Kiln accepts unordered duplicates and builds two component arrays.
The Boost adjoint uses `prod(herm(a), x)` on row-major storage.
The measured gap applies to that expression. A prebuilt column
representation has different costs. Kiln's forward widths 2, 4 and 8
took 29.41, 30.67 and 31.59 µs. Gathering short rows did not improve
on the scalar default here.
