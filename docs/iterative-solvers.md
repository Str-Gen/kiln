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
