# Iterative solvers

[Source](../src/datastructures/iterative_solvers.mojo) ·
[example](../examples/iterative_solvers.mojo) ·
[tests](../tests/test_iterative_solvers.mojo) ·
[driver](../benchmarks/iterative_solvers.mojo)

Run `pixi run test-iterative-solvers` and `pixi run example-iterative-solvers`.
Use the [Horizon protocol](horizon.md#verification-method).

## C109 · Sparse conjugate gradient

Borrow a finite square [CSR](sparse-matrix.md) system of order n
with z stored entries, right-hand side b and explicit initial guess x.
Require symmetry and positive definiteness. Check symmetry exactly.
Return the owned solution and a history of Euclidean norms of b−Ax
from the initial guess through every completed step. A cap of zero
still tests the initial guess. Zero rows solve the empty system.
Convergence means the explicit norm is at most the larger of the
absolute tolerance and the relative tolerance times ‖b‖₂.
Nonpositive curvature, numerical breakdown, stagnation and reaching
the cap are separate outcomes. No failure changes inputs.

### Validation and cost

`csr_matvec` also accepts rectangular matrices. Check the input
length and every element, including entries not referenced by any
stored coefficient. Traverse increasing columns with a Float64 fused
multiply-add per nonzero. Empty rows return positive zero. Work is
O(rows + columns + z + 1), including input validation, with one owned
Float64 per row. Reject nonfinite results. The pinned stdlib supplies
spans, fused arithmetic and square root. No matching sparse solver
was found. Compare against direct dense loops on all 110 combinations
of 0…9 rows and 0…10 columns with empty rows and signed weights.

For the square solve, start one cursor at each CSR row. Read entries
(i,j) in row order, consuming the next element of row j and requiring
column i and the same weight. Because incoming row indices increase
strictly for each column, a symmetric matrix passes. Passing matches
each of the z distinct entries with its reverse, so none can be
missing. The cursors take n integers and one linear pass.

For r=b−Ax and p initially r, step along p by α=(rᵀr)/(pᵀAp).
In exact arithmetic the updated residual is perpendicular to p.
Indeed p−r lies in the span of earlier directions, perpendicular
to r. For the next direction add (r′ᵀr′)/(rᵀr) times p to r′.
Using Ap=(r−r′)/α cancels its A-inner product with p.
Earlier directions remain A-orthogonal since their images lie
in the span of the earlier residuals. Thus each nonzero direction
minimizes the quadratic over one more dimension. Positive
definiteness gives strict curvature and at most n steps in exact
arithmetic. The curvature check only examines directions visited.
A successful solve does not certify positive definiteness.

Recompute b−Ax at each iterate. This costs a second sparse product
per step and makes the stopping test independent of recursive
residual drift. Rounding can spoil conjugacy, inflate forward
error on poorly conditioned systems and require more than n steps.
Use [scaled norms](numerical-stability.md) for termination.
The unscaled dot products used in the recurrence can still underflow
or overflow. Report breakdown for a lost positive residual square
or an unusable scalar update. Report nonpositive computed curvature
separately. A step that leaves the vector unchanged above tolerance
signals stagnation. Reject nonfinite arithmetic in the matrix
product, solution, residual or requested stopping bound. Require
nonnegative finite tolerances and a nonnegative cap with room
for cap+1 Float64 history entries. Append only as needed.

For k completed updates, time is O((1+k)(n+z+1)), with O(n) scratch,
n solution values and k+1 residual norms. Test eight orders through
33 on strictly diagonally dominant matrices with an explicit solution
and an independent [Cholesky](linear-systems.md) solve. Replay every
prefix to check each residual against the dense calculation. These
fixtures have eigenvalues in [2.75,9.25] by row sums. A 10⁻¹¹ absolute
residual target therefore permits 10⁻¹¹ componentwise solution error
including rounding. The 10⁻¹² norm comparison allows the different
orders of evaluation for these bounded sparse rows. Check a negative
and a zero denominator, loss and overflow of a residual square,
exhaustion, rounding to an unchanged iterate, an exact initial
solution, malformed arguments and unchanged inputs. Enumerate
all 729 assignments of −1, 0 or 1 to the six off-diagonal locations
of a three-row matrix with diagonal 4. Exactly 27 are symmetric.
Check the full residual for those and the rejection of the others.

### Intel checks and measurements

The [uBLAS comparison](references.md#c109--conjugate-gradient)
matched all 4,160 sparse product values bit for bit. Against
4,160 pivoted LU components, maximum absolute difference was
below 1.74 × 10⁻¹² and maximum scaled difference below 1.37 × 10⁻¹².
Only the products have a paired timing. The checked scalar
product took longer on all five inputs. Access to the reimaged
AMD machine remains pending. In this chapter timings are median
nanoseconds per call (MAD) over seven batches after two warmups
on Intel CPU 3. Include allocations, validation and result
destruction. Construct fixtures outside the timed regions.

| n | CSR build | Product | uBLAS product | CG from zero | Exact guess |
|---:|---:|---:|---:|---:|---:|
| 1 | 163 (2.9) | 51.3 (0.17) | 8.22 (0.70) | 430 (1.4) | 226 (1.8) |
| 17 | 587 (4.9) | 125 (1.2) | 52.6 (0.40) | 5,640 (7.3) | 577 (1.2) |
| 257 | 7,300 (12) | 1,110 (4) | 661 (0.92) | 95,200 (25) | 6,560 (5) |
| 4,097 | 143,000 (2,100) | 17,700 (44) | 11,900 (3.4) | 1,460,000 (3,400) | 107,000 (200) |
| 65,539 | 2,390,000 (14,000) | 314,000 (1,900) | 183,000 (480) | 23,800,000 (140,000) | 1,820,000 (11,000) |

## C110 · Restarted GMRES

`gmres` accepts a general square CSR matrix and uses the same
inputs, explicit stopping criterion and owned iteration history
as C109. Require positive `restart`, even when the initial guess
solves the system. Bound the number of stored basis vectors by
m=min(n,restart,max_iterations). A zero budget still tests the
initial solution. At a full restart, returning to the same vector
above tolerance is stagnation. An unchanged intermediate iterate
can be followed by a useful direction. Exhaustion inside a cycle
returns the latest projected solution. Unusable projected pivots
and loss of a new direction above tolerance indicate breakdown.

### One cycle

Start from x₀ with residual βv₁, ‖v₁‖₂=1. In step j apply A to vⱼ,
then project out v₁…vⱼ twice in order, accumulating the coefficients
of both passes in column j. The norm of what remains is the one
possible subdiagonal entry. Normalize it to obtain vⱼ₊₁ when another
direction is needed. Thus in exact arithmetic AVⱼ=Vⱼ₊₁Hⱼ with
orthonormal columns and upper Hessenberg Hⱼ. For a solution of
the form x₀+Vⱼy, minimizing the residual reduces to minimizing
‖βe₁−Hⱼy‖₂. Use the same orthogonal reduction principle as
[QR](linear-systems.md#c106--compact-householder-qr), with one new Givens
rotation per column. Apply all old rotations to the new column,
compute the last pivot using pinned `hypot`, and apply the new
rotation to the projected right-hand side. Solve the triangular
part by backward substitution. Each solve starts from the same
cycle origin. Only the final candidate becomes the next origin.

The restart saves memory at the price of discarding earlier
directions. There is no convergence guarantee. In finite precision
a pivot at most 32 machine epsilons times ‖Avⱼ‖₂ is treated as
unusable. A subdiagonal below the same threshold closes the space.
This is a local roundoff heuristic, with room for the two projection
passes and the rotations. It can fail for long bases or poorly
scaled columns. Subnormal norms can also lose relative precision
during normalization. A closed space may still give a converged candidate.
Check the true residual before reporting breakdown. Reject nonfinite
vector arithmetic. A nonfinite substitution or lost nonzero quotient
stops at the last completed iterate.

The reusable workspace holds nm basis values, m² triangular slots,
m cosines, m sines, m weights and m+1 projected values, a cycle
origin and a work vector. In addition keep one residual vector
and the returned solution. Thus the active payload including
output after k steps is at most 8(nm+m²+4m+4n+k+2) bytes excluding
spare capacity. Check the nm product before allocating. A cycle
of t steps costs O(tz+nt²+t³+n) for sparse products, projections,
candidate updates and repeated tiny triangular solves. Initialization
adds O(nm+n+z+1) time since m≤n. Work remains bounded for a restart
larger than n or the entire step budget.

### Independent checks

Use orders 0, 1, 2, 5, 11 and 23 with restarts 1, 2, 5 and Int.max.
Compare against dense pivoted LU and replay all prefixes through
convergence. The tested matrices have row dominance margin ≥2.25.
The 10⁻¹¹ absolute solution tolerance follows from the same residual
target and an inverse infinity norm below 1. Check residuals to
10⁻¹² for a few dozen rounding units in dense recomputation. For
one four-row Jordan block compare every iterate with an independent
least-squares fit using explicit powers Ar through Aᵏr and Householder
QR, allowing 10⁻¹² for the nonorthogonal power basis. A quarter-turn
with a unit start stalls under restart 1 and solves in two steps
under restart 2. A zero operator with a nonzero right-hand side
breaks down before a solution update.

On Intel the [additional 576 solves](references.md#c110--restarted-gmres)
gave maximum solution error below 2.37 × 10⁻¹² and maximum residual
norm discrepancy below 8 × 10⁻¹⁵. The C109 trace replay was identical.
All 4,160 nonsymmetric products matched uBLAS bitwise and maximum
absolute solution difference from pivoted LU was below 1.61 × 10⁻¹².
At n=65,539 the two input variants averaged 22 steps at restart 1,
16 at restart 4 and 14 at restart 16. The fewest iterations took
the most time. The longer cycle also required more projections.

| n | Restart 1 | Restart 4 | Restart 16 |
|---:|---:|---:|---:|
| 1 | 540 (2.6) | 543 (5.5) | 535 (1.7) |
| 17 | 16,100 (56) | 14,100 (19) | 22,000 (12) |
| 257 | 212,000 (200) | 186,000 (210) | 313,000 (110) |
| 4,097 | 1,550,000 (8,700) | 1,410,000 (9,300) | 2,100,000 (12,000) |
| 65,539 | 76,400,000 (80,000) | 65,000,000 (70,000) | 84,900,000 (390,000) |
