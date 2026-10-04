# Scalar fixed-reference NSGA-III

`nsga_iii` reuses `NSGAProblem` and `NSGAResult` from NSGA-II. The independently
usable `nsga_iii_select` returns survivor indices for a matrix of minimization
scores. This is a fixed-reference, **current-selection-set normalization**
variant. It provides the core needed after NSGA-II; historical ideal/extreme
point retention, reference-grid generation, constraint domination, and adaptive
reference insertion/deletion remain future work. Callers supply feasible
genomes and variation. No convergence, speed, or paper-result parity is claimed.

## Public contract

`nsga_iii_select(scores, reference_points, count=..., seed=...)`:

- Requires `0 <= count <= N`. References must contain at least one vector, all
  with the same positive dimension M, finite nonnegative coordinates, and at
  least one strictly positive coordinate per vector. Scores must each contain
  M finite Float64 values. Validate even when count is zero. Empty scores with
  count zero return an empty list after reference validation.
- References describe directions in **normalized objective space**, not raw
  aspiration coordinates. Any positive scaling of a direction is equivalent
  up to rounding. Duplicate directions are allowed; exact association ties
  prefer the first reference, so duplicates need not acquire members.
- Keep complete Pareto fronts in ascending rank and original-index order. If
  they exactly fill count, return directly. Otherwise normalize only those
  complete fronts plus the entire splitting front; worse fronts cannot affect
  normalization. Duplicate score rows remain distinct selectable indices.
- Associate points to the closest line through the origin and a reference.
  Count associations of already accepted points. Repeatedly sample uniformly
  among active references with smallest occupancy. An empty candidate niche is
  removed; an unoccupied niche selects its nearest candidate, and an occupied
  niche samples a candidate uniformly. Exact nearest-distance ties prefer
  original input order. Increment occupancy and remove the chosen candidate.
- The owned result has exactly count distinct indices. Borrowed inputs remain
  unchanged; no views escape. The output order records front order followed by
  niching selection order. Errors produce no partial result.

`nsga_iii(problem, initial_population, reference_points, objective_count=...,
seed=..., max_evaluations=...)` additionally requires P >= 2, M >= 1 and a budget
at least P. Validate parameters and references before callbacks. Copy and
once-evaluate the initial population. Generate at most P children per batch
from the unchanged parents, drawing both parent indices uniformly with
replacement. Give each `breed` a fresh UInt64 seed. Evaluate each child once,
then select P from parents followed by children, including a partial final
batch. On success evaluations equals the budget; generations counts batches.
Initialization-only runs preserve population order. Callback exceptions and
invalid score outputs propagate immediately; callback side effects are not
rolled back. There is no global random state.

The final `NSGAResult` owns population, scores, and recomputed Pareto rankings.
Crowding is retained for API compatibility/diagnostics and is never used in
NSGA-III selection or mating. Rank-zero points form the final population's
nondominated set, not an archive of all evaluated points. Genome copy behavior
is the caller's Copyable implementation; shared external mutable state requires
caller discipline. Result copy costs O(PM+PG), move O(1), for genome copy size G.

## Numerical conventions

All geometry uses scalar Float64. Before subtracting current-set coordinate
minima, divide every score by the same maximum absolute coordinate (use one
when all scores are zero). This bounds translated values by two and prevents
opposite-sign finite extremes from overflowing. Very small coordinates relative
to this scale can underflow; close values may lose differences when divided.
This is a finite-precision contract, not exact real arithmetic or guaranteed
invariance over arbitrary dynamic ranges.

Select each extreme by the achievement scalarizing function with axis weight
one and other weights 1e-6; ties use selection-set order. Solve the extreme-row
system E*x=1 with partial-pivot Gauss-Jordan elimination. Use intercepts 1/x.
Reject the entire solution when a pivot magnitude is <=1e-12 in scaled units,
a coefficient is nonpositive/nonfinite, an intercept is nonfinite or <=1e-12,
or a normalized column maximum would exceed 1e12. Fall back to coordinate
maxima for every axis. A zero fallback maximum maps that constant axis to zero.
These thresholds and the common-scale preprocessing are implementation choices.
The baseline recomputes extrema and minima from the current set each selection,
without retaining historical information across generations.

Reference normalization divides by the largest coordinate before computing its
Euclidean norm, avoiding squared-coordinate overflow/underflow for ordinary
nonzero directions. Association sums squared projection residuals directly;
it does not subtract nearly equal squared norms. Squared distances suffice for
ordering. Reproducibility requires identical inputs, policy, seed, compiler,
and floating-point settings; maintained tasks disable contraction.

## Invariants and complexity

CLRS, *Introduction to Algorithms*, fourth edition Chapter 20 informs the
acyclic dominance graph used by the existing ranker; Chapter 5 informs randomized
choice analysis. NSGA-III itself is not a CLRS algorithm. Front preservation
ensures no selected rank displaces a strictly better front. During niching,
occupancy equals accepted associations, and only unused boundary points are
eligible. Each iteration either accepts one point or disables a reference.
Since every remaining point has an association, the loop fills every slot.

For N input rows, M objectives, and R references, worst-case arithmetic work is
O(MN² + NM² + M³ + NMR + R²). Ranking uses O(MN²), extrema O(NM²), solving
O(M³), association O(NMR), and at most N+R niching iterations each scan R
references and N candidate slots. This contributes O((N+R)²), absorbed into
the stated bound for positive M. Validation/direction preparation adds O(MR+MN).
For N=0 or count=0, validation still occurs; the current implementation also
ranks scores before returning count zero. An exact-front cut skips geometry.
Total auxiliary/output storage is O(N²+NM+M²+MR+N+R); inputs are borrowed.
List growth contributes standard amortized allocation costs.

For a solver batch substitute N<=2P and add O(PG) genome copies and callback
costs. There are ceil((budget-P)/P) batches. Initial reference preparation,
copying, and score validation cost O(MR+PM+PG), plus evaluation callbacks;
final ranking costs O(MP²). Persistent/temporary storage adds O(PG). Rejection sampling in the
shared Philox helper has expected O(1) draws, without a finite worst-case draw
bound. Algorithmic bounds above exclude random-draw retries. No SIMD or
performance comparison is included.

## Validation and references

`pixi run test-nsga-iii` covers hand-calculated intercepts, three-axis niche
coverage, occupancy from earlier fronts, constant/singular normalization,
opposite-sign extreme finite scores, duplicate and rescaled references, empty
inputs, errors, exact and partial budgets, deterministic repeats, and owned
List and scalar Int genome specializations. One hundred deterministic matrices
with one to five objectives and every survivor count are checked against an
independent repeated-front-removal model for elitism and distinctness.
`pixi run example-nsga-iii` demonstrates a four-objective integer problem.
Both tasks join the aggregate tasks and require no ignored reference files.

The inspected Mojo 1.1.0 `collections`/`algorithm` exports supply List ownership
and functional/vectorized primitives, without a listed NSGA-III solver. Reuse
existing Pareto ranking and DE Philox helpers. No suitable Boost counterpart is
identified; external comparison is deferred. See [provenance](references.md#nsga-iii).
