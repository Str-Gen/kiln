# Exact fixed integer matrices

Use [exact matrix operations](../src/datastructures/exact_matrix.mojo)
on a square `MatrixRead` of compile-time size 1 through 8 with
`Int`, `Int64`, `UInt64` or [BigInt](big-integer.md) cells. These
operations run on Kiln's 64-bit targets. The source supplies checked
value reads. An [ArrayMatrixView](../src/datastructures/vector_matrix.mojo)
borrows a nested Array. A [StaticMatrixView](e-series/static-matrix.md)
can also supply the coordinates. Results own all their storage.
No operation mutates the input or retains a reference. A failing
read stops evaluation and propagates the error.

```mojo
from std.collections import Array
from datastructures import ArrayMatrixView, exact_determinant, exact_minor

def main() raises:
    var data: Array[Array[Int64, 3], 3] = [[2, 3, 5], [0, 7, 11], [0, 0, 13]]
    var a = ArrayMatrixView(data)
    print(exact_determinant(a), exact_minor(a, 0, 0))  # 182 91
```

## E277 · Determinants and individual minors

`exact_determinant(a)` returns a BigInt, including zero on a
singular matrix. `exact_minor(a,i,j)` gives the determinant after
deleting row i and column j. Check both zero-based indices before
reading anything. Read each retained cell once in row-major order.
For size one the minor is the empty determinant 1 with no reads.
The minor excludes the checkerboard sign. For a writable deletion
view use [MinorMatrixView](../src/datastructures/minor_matrix.mojo).
For checked fixed-width arithmetic at sizes 1–4 see
[small_determinant](e-series/small-determinant.md).

Use bottom-up dynamic programming as in CLRS, *Introduction to
Algorithms*, fourth edition, chapter 14. For a mask S of selected
columns let D[S] denote the determinant of those columns, in
increasing order, restricted to the first |S| rows. Start with
D[∅] = 1. Expand the last row r = |S|−1. For the column c of
zero-based position j in S, add

```text
(−1)^(r+j) × a[r,c] × D[S without c]
```

The sign alternates with every set bit, including zero terms.
Removing any bit decreases the mask, so every smaller determinant
is available. Induction on mask size gives the determinant at
the full mask. This is the ordinary Laplace expansion grouped by
shared submatrices.

At dimension n the table has 2ⁿ entries. Each of the n columns
occurs in 2ⁿ⁻¹ masks. Charge O(1+n2ⁿ) integer operations, O(n²)
source reads and O(n²+2ⁿ) stored integers. For a minor use the
retained dimension. With b ≥ 1 magnitude bits per input, every
partial sum is bounded by n! × 2^(nb), just by counting products
in the permutation expansion. Thus L = O(1+n(b+log(n+1))/32)
32-bit words suffice per value. With quadratic multiplication a
worst-case bound is O((1+n2ⁿ)L²) word operations plus reads and
O((n²+2ⁿ)L) words. Heap storage follows BigInt ownership.

Run `pixi run test-exact-minor` and `pixi run example-exact-minor`.
[Tests](../tests/test_exact_minor.mojo) compare small minors with
the independent permutation expansion, check all supported sizes,
large cancellations, strided aliases and exactly which cells are
read. See the [Boost reference](references.md#boostqvm-exact-integer-matrices).
