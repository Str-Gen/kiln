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

## E278 · Cofactors

`exact_cofactor(a,i,j)` gives (−1)^(i+j) times the selected
minor with the same checks, work and read order.
`exact_cofactors(a)` returns a nested row-major Array of all
signed cofactors. It reads all n² inputs once in order, even at
size one where the result is [[1]]. These operations apply to
singular inputs. Return independently owned BigInts and propagate
read errors. The full table has the same asymptotic time and space
bounds as a single determinant.

To see why, regard each D[S] as a polynomial of the cells.
The coefficient of a given cell in det(A) is its cofactor by
expansion along that row. Differentiate the subset recurrence
in reverse mask order. Maintain the accumulated derivative T[S]
of the final determinant with respect to D[S]. Start with one
on the full mask and zero elsewhere. For each term with sign e
and predecessor P = S without c, accumulate

```text
C[r,c] += e × T[S] × D[P]
T[P]   += e × T[S] × a[r,c]
```

All incoming contributions to T[S] come from larger masks and
are complete when S is processed. The constant D[∅] needs no
derivative. Zero T[S] permits skipping the entire state. A zero
cell alone does not permit skipping its cofactor update. The
reverse pass touches each edge at most once and uses one extra
table. Each partial sum groups signed permutation products from
disjoint rows, so the determinant's word bound still suffices.

Run `pixi run test-exact-cofactors` and
`pixi run example-exact-cofactors`. The [tests](../tests/test_exact_cofactors.mojo)
cover all binary 3×3 matrices, independent two-by-two formulas,
row and column expansions, singular matrices with a nonzero
cofactor, zero matrices and failed source reads.

## E279 · Adjugates

`exact_adjugate(a)` returns a nested Array of BigInts.
`exact_adjugate_and_determinant(a)` returns the same adjugate
and its determinant denominator det(a) together, evaluating each
input cell exactly once in row order. Both use the same type,
shape, read and error contract as `exact_determinant`. Results
are independent of the source. At size one the adjugate is [[1]],
including when the determinant is zero. No division is required.

The adjugate is the transpose of the cofactor table. A compile-time
choice accumulates each cofactor contribution directly at [c,r].
Transfer the already computed full-mask determinant for the pair.
Both forms keep the same bounds as the full cofactor computation.

The (i,j) entry of A adj(A) expands along row j after replacing
that row with row i. If i = j this gives det(A), otherwise two
equal rows force zero. The same argument for columns proves
adj(A) A = det(A) I. Both identities hold even at singularity.
The adjugate can be nonzero when the determinant vanishes.

Run `pixi run test-exact-adjugate` and
`pixi run example-exact-adjugate` for [two-sided identities,
one-pass reads, singular cases and a second adjugate](../tests/test_exact_adjugate.mojo).

## E280 · Rational inverse

`exact_inverse(a)` returns a nested row-major Array of reduced
[BigRational](big-rational.md) entries. Use the same input types,
shape, order of reads and ownership rules as `exact_determinant`.
Reject exactly zero determinants with an error. For size one
return the reciprocal of the nonzero cell.

Compute the determinant first and stop on singularity. Otherwise
accumulate the adjugate from that snapshot. Dividing every entry
by the determinant gives the inverse by both identities above.
Integer cancellation and denominator sign normalization give a
coprime numerator and positive denominator, with 0/1 for zero.
No rounding or tolerance is involved. Transfer each numerator
to its rational reduction. Cost is the determinant and adjugate
bounds plus n² reductions on O(L) words. Quadratic reduction
cost gives O((n2ⁿ+n²)L²) total word operations plus reads and
O((n²+2ⁿ)L) storage. For a common denominator without individual
reductions use `exact_adjugate_and_determinant` and check for zero
before dividing.

Run `pixi run test-exact-inverse` and `pixi run example-exact-inverse`.
[Tests](../tests/test_exact_inverse.mojo) require zero rational
residuals on both sides. For diagonally dominant examples up to
size four compare rounded answers with the independent
[Float64 inverse](e-series/small-inverse.md) to absolute error
below 10⁻¹⁴. Further cases cover machine endpoints, determinant
−1 under severe cancellation, negative determinants with large
common factors, singularity, source errors and ownership.

## Choosing the arithmetic

A shared arithmetic trait specializes the subset and reverse
recurrences for Int and BigInt. The choice never changes the
public result type. For a retained dimension n, compute at compile
time the largest power of two B satisfying n! Bⁿ ≤ Int.max. Divide
the available budget by each factor of n! and then by 2ⁿ per
doubling. On 64-bit targets the exponents for n = 1…8 are
62, 30, 20, 14, 11, 8, 7 and 5.

Use the word specialization only when every retained machine
input lies in [−B,B]. Compare unsigned values before conversion
and check signed bounds without taking an absolute value. Every
prefix or suffix uses distinct rows. Their product in a cofactor
omits the differentiated row. Every sum, including an incomplete
one, contains at most n! products of at most n factors. Hence
all terms, sign changes and partial sums fit the signed word.
Widen only the final results. Otherwise promote the saved inputs
to BigInt before any determinant arithmetic. BigInt sources always
use that path. No fallback rereads the source.

Tests compare all dimensions on either side of both signed
cutoffs, including the cutoffs themselves and Int.min and Int.max,
with identical matrices represented directly by BigInts.
