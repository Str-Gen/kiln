# Direct linear systems

[Source](../src/datastructures/linear_systems.mojo) ·
[example](../examples/linear_systems.mojo) ·
[tests](../tests/test_linear_systems.mojo) ·
[driver](../benchmarks/linear_systems.mojo)

Run `pixi run test-linear-systems` and `pixi run example-linear-systems`.
Follow the [verification protocol](horizon.md#verification-method).
Tables give median nanoseconds per call (MAD) on CPU 3 of each host,
seven batches after two warmups. Prepare fixtures and validate
results outside timing. Byte counts exclude allocator overhead.
Native workload checksums agreed across CPUs.

Inputs use [MatrixView](dense-matrix.md) and immutable spans.
Factors own row-major Float64 data. Copies are independent.
Repeated queries return fresh results and leave all arguments
unchanged even on failure. Use finite data and gradual underflow.
The pinned stdlib supplies scalar arithmetic and spans. No matching
factorization interface was identified. See also CLRS fourth
edition chapter 28 for matrix algorithms and substitution.

## C105 · Cholesky factorization

`CholeskyFactorization` checks square shape, storage size, all
entries for finiteness and exact symmetry. Order zero is valid.
For j≤i subtract products of preceding lower entries from Aᵢⱼ
with fused updates. The remaining term in LLᵀ is LᵢⱼLⱼⱼ.
Divide by the positive earlier diagonal, or take the positive
square root on the diagonal. Thus each processed entry satisfies
the reconstruction identity up to rounding. Report the first
nonpositive computed pivot with its zero-based index. Reject
nonfinite arithmetic and lost nonzero quotients. A nearly
singular positive definite input can fail in finite precision.

Construction costs O(n³+1) with 8n² retained bytes, including
upper zeros. `lower()` copies that storage. `solve` requires
n finite values and applies C47 twice using a transpose view.
O(n²+1) time with n temporary and n output values. Check empty,
negative-stride, indefinite, singular and asymmetric inputs.
Recover dyadic factors exactly through n=33. Compare solutions
to pivoted LU within 10⁻¹² on well-conditioned fixtures.
[Boost.uBLAS](references.md#c105--positive-definite-systems)
matched 10,400 solution entries on each CPU.

Factor reuse had lower medians at all five sizes on both hosts.

| n | AMD reuse | AMD rebuild | Intel reuse | Intel rebuild |
|---|---:|---:|---:|---:|
| 1 | 40.6 (0.024) | 64.8 (1.3) | 108 (0.16) | 170 (0.66) |
| 16 | 338 (1.8) | 1.05e+03 (4.5) | 431 (9.8) | 1.25e+03 (26) |
| 64 | 3.68e+03 (3.8) | 2.76e+04 (2.8e+02) | 4.42e+03 (53) | 2.82e+04 (80) |

## C106 · Compact Householder QR

`QRFactorization` accepts finite m×n input with m≥n, including
zero columns. Compute the norm of each trailing column after
division by its maximum magnitude. Choose β opposite in sign
to the leading component α. In scaled coordinates form a vector
v with leading one and tail xᵢ/(α−β). Set τ=1−α/β, or zero
for a zero column. This avoids cancellation and forming a large
unscaled difference. Reject nonfinite intermediates and lost
nonzero reflector components.

H=I−τvvᵀ is symmetric and orthogonal since τ=2/(vᵀv) for
a nontrivial reflector. H sends the current column to the axis
and preserves earlier zeros. Store the rescaled β and remaining
upper entries of R above the reflector tails. Applying reflectors
in increasing order computes Qᵀ, reversed order computes Q.
Both operations copy m finite inputs and require O(m(n+1)+1)
time. `upper()` returns the n×n leading triangle with zeros
below. No borrow escapes. Factorization uses O(mn²+1) time,
8(mn+n) retained bytes and n temporary peaks.

`first_small_diagonal()` returns −1 or the first index where
the absolute diagonal is at most tolerance times its original
column peak. Default min(0.5,8mε), accepted range [0,1).
An unpivoted diagnostic can miss ill conditioning. Check every
basis vector through 32 rows for orthogonality within 5×10⁻¹⁴
and reconstruction within 2×10⁻¹² on bounded inputs. Check zero,
near-dependent and repeated columns and scales 10⁻²⁵⁰ and 10²⁵⁰.
On Intel [Boost.uBLAS](references.md#c106--compact-qr) agreed
on 35,460 thin-factor entries and applications within 7.55 × 10⁻¹⁵
absolute error after normalizing signs. This comparison uses
known dyadic factors, excludes rank loss and is pending on AMD.

Applying previously stored reflectors gave lower medians in all
four groups on each CPU.

| n | AMD reuse | AMD rebuild | Intel reuse | Intel rebuild |
|---|---:|---:|---:|---:|
| 1 | 20.9 (0.16) | 75.3 (0.13) | 21.4 (1.2) | 69.6 (0.62) |
| 16 | 454 (0.16) | 5.86e+03 (5.7) | 442 (0.82) | 6.15e+03 (39) |
| 64 | 7.47e+03 (89) | 3.53e+05 (2.5e+03) | 7.67e+03 (9.1) | 3.47e+05 (3.6e+02) |

## C107 · Least squares with reusable QR

`QRFactorization.least_squares(rhs)` accepts m finite values
and requires full column rank. Reject an incorrect length or
a flagged diagonal before applying Qᵀ. Use the leading n
transformed values as the right-hand side for C47 upper
substitution. The lower reflector tails are never read as R.
The remaining m−n values determine the irreducible residual
because Q preserves Euclidean lengths. This avoids forming AᵀA.
A small diagonal can amplify rounding even when unflagged.

O(m(n+1)+1) work, m temporary and n owned output values. For
n=0 validate the right-hand side and return no coefficients.
Check exact projections, rejection of dependent columns and reuse.
For integer predictors compute the independent intercept and slope
from exact integer sums, allowing 10⁻¹² absolute error. Check
residual sum and predictor dot product below 10⁻¹⁰ and 10⁻⁸
respectively to account for the longer weighted reduction.
A25 is absent from this branch. On Intel [Boost.Math](references.md#c107--least-squares)
agreed on intercept and slope for 512 one-predictor fits within
3.60 × 10⁻¹³ absolute error. This comparison is pending on AMD
and does not cover the general multi-column solve.

Factor reuse had lower medians in all four groups on each CPU.

| n | AMD reuse | AMD rebuild | Intel reuse | Intel rebuild |
|---|---:|---:|---:|---:|
| 1 | 43.3 (0.078) | 106 (0.31) | 47.1 (0.85) | 91.9 (0.32) |
| 16 | 614 (0.62) | 5.87e+03 (8.1) | 624 (12) | 6.28e+03 (28) |
| 64 | 9.35e+03 (35) | 3.5e+05 (4.5e+02) | 9.52e+03 (44) | 3.47e+05 (4.4e+02) |

## C108 · Tridiagonal elimination

`tridiagonal_solve(lower,diagonal,upper,rhs)` accepts finite
coefficients with n diagonal and right-hand side values and
max(n−1,0) values on each adjacent diagonal. Entry i in the
lower array is A[i+1,i] and in the upper array A[i,i+1].
Empty input gives an empty result. All input spans remain
unchanged and may overlap. Only the diagonal and right-hand
side need copies, 16n bytes including the owned solution.

Eliminate the subdiagonal in increasing row order. Each pivot
row has only the diagonal and next coefficient remaining, so
the subtraction changes one diagonal and one right-hand side
without introducing fill. In reverse order each row has at most
one known neighbor. Thus both passes take O(n+1) time.
Report a computed zero pivot by index. This can occur for
invertible systems that require row exchanges. Use pivoted
[LU](dense-matrix.md) for such inputs. Small nonzero pivots
can magnify error. Reject nonfinite intermediates and lost
nonzero multipliers.

Compare diagonally dominant cases through n=65 with independently
formed dense pivoted LU and explicit residuals. The absolute
10⁻¹³ thresholds allow several dozen rounding units for bounded
coefficients and solutions. Check singular leading blocks, shape,
nonfinite input, overflow and failure rollback. On both CPUs the component,
example, separate package consumer and [full wave](horizon.md#full-native-checks)
passed. The Intel [external comparison](references.md#c108--tridiagonal-systems)
covered 260 systems and 8,580 solution entries. The largest absolute
and scaled differences from pivoted uBLAS LU were 8.89 × 10⁻¹⁶ and
4.09 × 10⁻¹⁶ rounded up. This comparison remains pending on AMD.

| Rows | AMD solve with copies | Intel solve with copies |
|---:|---:|---:|
| 1 | 30.6 (0.020) | 29.04 (0.012) |
| 17 | 225 (0.19) | 214 (0.34) |
| 257 | 3,176 (2.6) | 2,992 (2.1) |
| 4,097 | 51,142 (139) | 47,553 (85) |
| 65,539 | 817,193 (526) | 771,571 (3,866) |
