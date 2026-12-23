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

## C111 · Jacobi preconditioning

`JacobiPreconditioner(a)` owns the n diagonal values of a square
CSR matrix. Reject the first missing or zero diagonal by index,
including duplicate entries that cancelled during assembly. A
zero-order matrix yields a zero-dimensional preconditioner. The
no-argument constructor gives the identity for any dimension.
Copies are independent. `apply` divides a finite vector by the
diagonal into fresh storage. Reject length mismatches, overflow
and a quotient rounded to zero from a nonzero numerator.

Pass a borrowed preconditioner to either solver. Require matching
order and a positive diagonal for CG. Use ordinary left scaling in
GMRES. Keep stopping criteria and returned norms in the original
system, even when the scaled norms are much smaller. Neither
operation changes input vectors, the matrix or preconditioner.

The scaling object is a snapshot. Reuse it across right-hand sides.
The solver checks the order, without re-reading matrix diagonal
values. Applying an earlier scaling to a different matrix of the
same order uses that supplied D. Construct it from the current
matrix for Jacobi. Each CSR scan stops at the first column at least
as large as its row index. Stored zeros are omitted, so a failed
lookup detects a zero diagonal. Construction costs O(n+z+1) time
and 8n retained bytes. Applying costs O(n+1) and 8n output bytes.
Division avoids materializing potentially overflowing reciprocals.
A solve checks D before accepting an exact initial guess.

Set z=D⁻¹r, ρ=rᵀz. CG starts from p=z and uses α=ρ/(pᵀAp) and
β=ρ′/ρ with p′=z′+βp. For positive D this is ordinary CG on
D⁻¹ᐟ²AD⁻¹ᐟ² with unknown D¹ᐟ²x, preserving symmetry and positive
definiteness. GMRES scales both its starting residual and each
basis product by D⁻¹. Its projected objective minimizes the scaled
norm, so the recorded unscaled norm can increase. Test a case
whose initial scaled norm is 10⁻¹² while its true norm is one.
Check the first CG step against direct division to 10⁻¹⁴ and all
three GMRES iterates against manually row-scaled inputs to 10⁻¹³.
These modest powers of two have exact quotients and well-separated
pivots. Each solver reuses its residual buffer and keeps the
previous asymptotic bounds. Preconditioning can worsen convergence.

On Intel [the uBLAS comparison](references.md#c111--jacobi-preconditioning)
matched all 8,320 scaled values bitwise. Replaying C110 gave the
same products and solutions. On the diagonal 16ⁱ at orders 2, 4,
6, 8 and 10 the unscaled CG step counts were 2, 5, 10, 20 and 44.
Unscaled GMRES with restart n took n steps. Both scaled solvers
took one step and returned the exact all-ones vector in these
cases. At n=10 the unscaled CG residual norm was 0.00106, enough
to pass the relative test against a RHS norm over 6.8 × 10¹⁰.
A small relative residual can still allow significant error in
the first coordinate.

For timings with repeated diagonal values 1, 16, 256, 4096 and
restart 4, both solvers lost time to scaling on the singleton.
All other displayed sizes benefited on this CPU. These diagonal
systems make Jacobi an exact inverse. Build time is separate.

| n | Build D | Apply | CG | Scaled CG | GMRES | Scaled GMRES |
|---:|---:|---:|---:|---:|---:|---:|
| 1 | 14.5 (0.067) | 14 (0.088) | 152 (0.31) | 155 (1.8) | 237 (0.62) | 269 (4.6) |
| 17 | 32.5 (0.044) | 33.3 (0.25) | 1.06e+03 (1.1) | 410 (3.4) | 2.07e+03 (1.9) | 681 (2.1) |
| 257 | 442 (1.6) | 696 (3.3) | 2.92e+04 (72) | 1e+04 (11) | 5.75e+04 (47) | 1.6e+04 (15) |
| 4097 | 6.45e+03 (33) | 1.04e+04 (24) | 5.53e+05 (1.4e+03) | 1.62e+05 (2e+02) | 9.4e+05 (5.2e+03) | 2.6e+05 (1.5e+03) |
| 65539 | 1.1e+05 (1.7e+03) | 1.79e+05 (2.9e+02) | 9.46e+06 (1.8e+04) | 2.78e+06 (1.2e+04) | 1.61e+07 (5.4e+04) | 1.97e+06 (6.9e+03) |

## C112 · Power iteration

`power_iteration` estimates a dominant real eigenpair of a
nonempty square CSR matrix from a nonzero, finite initial vector.
Each normalized iterate v has a Rayleigh quotient λ and residual
‖Av−λv‖₂. Stop when that norm is at most max(atol,rtol ‖Av‖₂).
The test is unchanged by reversing the sign of v, including when
a negative eigenvalue reverses it on every step. Test the initial
vector before spending any of the update budget.

Inspect diagonal matrices for tied magnitudes and subdominant
solutions. Flag a return to the same direction up to sign after
two steps above tolerance as a possible cycle. A single start
cannot certify dominance or multiplicity for a general matrix.
An eigenvector orthogonal to the start in a symmetric problem can
remain invisible. A small residual alone does not establish a gap.

### Direction, convergence and failure

Divide a nonzero start by its largest absolute coordinate and
then by its [C103 length](numerical-stability.md#c103--scaled-vector-norms).
This also handles starts with subnormal entries or a norm too large
to represent. In exact arithmetic direction k is proportional to
Aᵏv₀, by induction on multiplying and rescaling. For a diagonalizable
real matrix with a unique largest magnitude, a nonzero coefficient
on its eigenvector and a nonzero leading eigenvalue, other modes
shrink relative to it by powers of their eigenvalue ratios.
Ill-conditioned eigenvectors can delay convergence. The quotient
vᵀAv/vᵀv minimizes the residual for fixed v by scalar projection.

Return an owned unit direction and residual history with the
quotient, status and evidence. The two tolerances must be finite
and nonnegative. Reject negative caps or caps without room for all
Float64 norms. Inputs are unchanged. Report nonfinite products,
norms, quotient or threshold as arithmetic failures. Tiny components
can underflow, including in an action rounded entirely to zero.
A zero action has zero measured residual. Treat such a result with
care on a nonzero operator.

Inspect the diagonal once, counting omitted entries as zeros.
`unique_diagonal` and `tied_diagonal` describe the largest absolute
diagonal value. At a small residual return `non_dominant` if every
coordinate on the largest magnitude is exactly zero in the returned
vector and the peak is positive. Other small residuals give
`converged`. Even a diagonal matrix can have close enough modes to
pass a loose tolerance before separating them.

For a general matrix start with `unverified`. Stop as `ambiguous`
if a direction recurs after two updates with residual still above
tolerance. Mark `possible_cycle` on a general matrix. Compare both
global signs in infinity norm within 32 binary64 epsilons. This is
a heuristic for a few rounding errors in two normalizations.
It can miss a long or noisy cycle, or flag an almost stationary
iterate. Complex eigenpairs need not produce a two-cycle.
Otherwise report the iteration limit after the last residual check.

Keep v, the preceding direction, Av and a residual work vector.
Swap buffers after each complete update. The active vector and
history payload totals 8(4n+k+1) bytes after k updates, excluding
spare capacity. Each of k+1 iterations takes O(n+z) time for z
stored entries, including the scalar sparse product.

### Independent checks

Rotate two eigenvectors using the unit direction (3,4)/5 with
leading eigenvalue ±7 and second eigenvalue 0 or ±2. Replay every
prefix, comparing dense residuals to 10⁻¹³ and the sign-invariant
projection to 10⁻¹². The gap of at least five and relative stopping
target of 10⁻¹² support a quotient tolerance of 10⁻¹¹. Include
a missed eigenspace, a repeated eigenvalue, opposite signs of
equal magnitude, a quarter-turn, a reflection, an exhausted cap,
a zero matrix, nonfinite inputs and rejected overflow.

On the [timing fixtures](references.md#c112--power-iteration)
with leading t, remaining d and unit-magnitude starting entries,
put r=(d/t)ᵏ and s=(n−1)r². Normalize the signed coordinates
(1,r,…,r) by √(1+s), accounting for initial signs and sign(t)ᵏ.
The quotient is (t+ds)/(1+s), residual |t−d|√s/(1+s).
Allow 10⁻¹¹ vector error for 48 normalizations and 10⁻⁹ absolute
quotient and residual error for scalar dot products of up to
65,539 terms. These tolerances exceed n times machine epsilon
for the inner products and remain well below the slow fixture's
gap of 1/1024.

On Intel all 1,016 uBLAS product entries matched bitwise and
the 56 estimates differed from the reference quotients by at
most 1.78 × 10⁻¹⁵. The C111 trace and earlier timing checksums
were unchanged. At n=65,539 the positive and negative modes
took 37 and 39 updates. The small gap exhausted all 48 steps.
The opposite-sign tie stopped as ambiguous after two updates.
All singleton cases converged immediately. These median ns
(MAD) measure distinct stopping outcomes on Intel.

| n | Positive | Negative | Small gap | Opposite signs tied |
|---:|---:|---:|---:|---:|
| 1 | 109 (8.6) | 99.9 (0.43) | 99.3 (0.072) | 99.4 (0.21) |
| 17 | 2.07e+04 (12) | 2.2e+04 (16) | 3.17e+04 (1.1e+02) | 2.04e+03 (1.3) |
| 257 | 3.41e+05 (1.1e+03) | 3.57e+05 (1.2e+03) | 4.9e+05 (5.7e+02) | 2.91e+04 (38) |
| 4097 | 5.93e+06 (4.3e+03) | 6.31e+06 (5.1e+04) | 8.09e+06 (2.2e+04) | 4.75e+05 (3.1e+03) |
| 65539 | 1.02e+08 (1.2e+05) | 1.07e+08 (1.2e+05) | 1.32e+08 (1e+05) | 7.81e+06 (1.7e+04) |

The clean wave 28 suite passed all 733 cases and three custom
runners on Intel. The reimaged AMD host remains unverified.

## Larger systems with known answers

A separate native consumer checks the [C128 package](horizon.md#wave-32-integration-checks)
on Intel. The optimized and AddressSanitizer runs gave the same
outputs. These checks use exact input data and closed-form
solutions, independent of the sparse matrix and solver code.

### Scaled grids

Take square grids of width w=1, 7, 17, 33 and 65. Number the
cells i=yw+x starting at zero. Set the diagonal of D to
`2^(((3x+5y) mod 9)−4)`.
Use two vectors z, a center impulse and ((37i+3y) mod 17)−8.
Treat absent neighbors as zero. In both tests, compute the
right-hand side directly from the grid before solving.
Assemble sparse rows in reverse order, splitting every diagonal
into contributions of one quarter and three quarters.

* For conjugate gradient, A has diagonal 65/16 and four neighbor
  coefficients of −1. Solve DAD x = DAz. The answer is D⁻¹z.
  The symmetric A has positive diagonal and is strictly diagonally
  dominant, so it is positive definite, as is DAD by congruence.
* For GMRES, B has diagonal 5, horizontal coefficients −3/2 on
  the left and −1/2 on the right, and vertical coefficients −1.
  Solve DB x = DBz with restarts 2, 7 and 31. The answer is z.

Check that multiplying the exact answer by the assembled matrix
reproduces the right-hand side exactly. Start at zero, apply
Jacobi scaling and allow 256 updates at relative tolerance 10⁻¹².
Recompute the original residual on the grid, grouping neighbors
before subtracting them from the diagonal term. Accumulate its
Euclidean norm by folding `hypot`. Allow a difference of 2×10⁻¹⁴
times the norm of the right-hand side from the last reported
residual, a two-percent check on the stopping threshold for
these fixtures.

Also check solution errors directly. Divide the residual
by D entrywise and use Dx for the first grid and x for the
second. Take the row of maximum absolute error. Diagonal dominance
bounds that error by the maximum absolute residual divided by
the minimum row margin, 1/16 for A or 1 for B. Allow 64 binary64
epsilons times the largest absolute computed grid value for
rounding in the residual, covering a handful of operations on
terms with total absolute coefficient at most nine. For DAD,
undoing the final scale costs at most another factor of 16.

All 10 conjugate gradient solves and 30 GMRES solves converged
within 111 and 67 steps respectively. Maximum relative residuals
were below 9.33×10⁻¹³ and 9.96×10⁻¹³. Maximum absolute solution
errors were below 3.75×10⁻⁹ and 6.38×10⁻¹¹. The difference in
scales illustrates why a residual alone is insufficient to
bound forward error without conditioning information.

### Signed stars

For n=2, 7, 31, 257 and 4,097 use a star graph with hub ⌊n/2⌋
and one edge to each other vertex. Multiply the graph Laplacian
by either sign. From a hub impulse, the first multiplication
gives that sign times the vector with hub entry n−1 and all
others −1. Its eigenvalue is the same sign times n. Vectors
vanishing at the hub and summing to zero have eigenvalue ±1,
and the constant vector is in the nullspace.

At relative tolerance 10⁻¹² all ten runs stopped after one
update. Check the eigenvalue to the same relative tolerance
and each component to 10⁻¹⁴ absolute, allowing rounding in
normalization. The largest component error against the signed
unit vector was below 2.8×10⁻¹⁷. The library correctly left
dominance unverified. Pair each matrix with its negative as
a second diagonal block and start both hubs at one. The two
dominant components then have equal weight and eigenvalues
of opposite sign.
All ten such runs reported a possible cycle after three updates.
