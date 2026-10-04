# Scalar MOEA/D

`moea_d` minimizes multiple objectives by assigning one incumbent genome to each
fixed weight vector. It reuses `NSGAProblem` for the associated `Genome` type,
`evaluate` and `breed` callbacks; it does not use nondominated sorting or crowding
for survival. `MOEADResult` returns subproblem-ordered `population`, matching
`scores`, the historical `ideal`, `evaluations` and completed `generations`.
See [the example](../examples/moea_d.mojo) and [references](references.md#moead).

## API and behavior

- Require P >= 2 initial genomes, M >= 1 objectives, P weight rows of dimension M,
  1 <= neighborhood_size T <= P, and max_evaluations B >= P. Weights must be
  finite, nonnegative and nonzero in each row. Empty populations/weights are
  errors. All configuration checks precede callbacks.
- Normalize each weight row by its maximum, then by the scaled sum. This avoids
  overflow for large finite weights. Neighborhoods use squared Euclidean
  distance between normalized rows. Self is always first; remaining neighbors
  are ordered by distance then original index. Duplicate rows are valid.
- Copy and evaluate every initial genome once. Scores must have exactly M finite
  Float64 values. The ideal point is the componentwise minimum over all valid
  evaluations, including children that do not survive.
- Visit subproblems 0..P-1 in each sweep. Draw two neighborhood positions
  independently with replacement from the existing explicit Philox adapter,
  then a UInt64 seed for `breed`. Self mating and T=1 are supported. `breed`
  owns feasibility, mutation, crossover and any repair; it returns one child.
- After evaluating a child, update the ideal first. For each neighbor j, compare
  child and incumbent using j's weights and the same updated ideal:
  `g(f,w,z) = max_k(max(w[k], 1e-6) * (f[k] - z[k]))`.
  All differences are nonnegative because z includes both evaluated candidates.
  Replace on **less than or equal**, so scalar ties favor the child. Copy the
  child and its scores separately into each replaced slot. There is no
  replacement limit; updates are visible to subsequent mating in this sweep.
- Exactly B evaluations occur on successful return. A final partial sweep visits
  the prefix of slots and applies every update. `generations` counts only full
  P-child sweeps: `(B-P)//P`. Initialization alone returns zero generations.
- Callbacks borrow genomes unchanged; the solver never mutates input population
  or weights and returns independent owned data. Callback errors and invalid
  objective outputs propagate; callback side effects are not rolled back.
  Copyable owning genomes, including List, are supported. Snapshot edits do not
  automatically update related result fields. No borrowed views are exposed.

## Numerical scope and choices

The 1e-6 floor applies to all normalized weights below that threshold, including
zeros; it prevents endpoint subproblems from completely ignoring an objective.
It does not alter neighborhood distances. Extremely disparate weights may
underflow during normalization; the floor still applies in scalarization.
Distances, comparisons and ties follow Float64 arithmetic. If an objective
subtraction overflows, scalarization distributes the weight before subtraction.
If the weighted distance still overflows, it raises rather than treating two
infinities as a meaningful tie. Rescale objectives to avoid this. Subnormal
underflow and rounding can still merge distinct costs/distances. No exact-real
or cross-platform bitwise equivalence is promised. Initialization-only runs
need no scalar comparisons and accept all finite scores.

Deterministic callbacks, inputs, seed, compiler and floating-point mode reproduce
a run. Objective scale matters; automatic objective normalization, weighted-sum
and PBI decomposition, adaptive weights, external archives and convergence
stopping are outside this initial scalar implementation. The final population
can contain dominated/duplicate solutions. Call `pareto_ranking(result.scores)`
explicitly when a final nondominated subset is needed (additional O(M*P²) time
and O(P²) auxiliary space). This does not recover discarded historical points.
There is no guarantee of global optimality, uniform Pareto coverage or superiority
over NSGA-II. No measured speed or solution-quality comparison is claimed.

## Invariants and cost argument

The initial copies establish one genome/score pair per weight slot. Each
replacement copies both fields from one evaluated child, preserving their
correspondence and population size. Taking a componentwise minimum after every
evaluation proves the ideal invariant inductively. Neighborhoods remain fixed,
contain T distinct valid indices, and include self; repeated minimum extraction
with index-order scans proves the stated distance ordering. A replacement never
increases that neighbor's scalar cost **under the current ideal**. Changing the
ideal can change historical costs, so incumbents are not necessarily globally
best among all points ever evaluated for the final ideal.

For unit-cost scalar operations, setup uses O(P*M) normalization and objective
bookkeeping, plus O(P²*M + P²*T) neighborhood construction: each of P rows
computes P distances and selects T-1 nearest indices by full scans. It retains
O(P*T) indices and only O(P) distance/visited scratch. Each of K=B-P children
uses O(T*M) arithmetic and up to T genome copies and destructions. Total
noncallback arithmetic is O(P²*(M+T) + K*T*M). B evaluations and K breeding
calls have caller-defined costs; initial P genome copies and replacements must
be charged separately. Bounded random draws use rejection and are expected
O(1), with no finite worst-case number of retries. List growth is amortized;
individual reallocations can copy/move their current buffer.

Total storage is O(P*(M+T)) scalar/index entries plus P incumbent genomes, one
child and callback working memory; result storage is O(P*M) plus P genomes.
Result copying is linear in that owned data (including genome copy costs),
and moving is O(1). There is no unbounded historical archive.
CLRS *Introduction to Algorithms*, fourth edition §§2.1–2.2 informs loop
invariants and cost analysis, and Chapter 5 informs randomized reasoning;
MOEA/D itself is sourced from Zhang and Li, not CLRS. Inspected Mojo 1.1.0
collection/algorithm exports provide owning List storage but no MOEA/D solver.

## Validation

`pixi run test-moea-d` checks 100 deterministic trajectories with 1–4 objectives,
2–8 genomes, varying T and partial budgets against an independent integer
Tchebycheff recurrence and rank-count neighborhood oracle. It compares mating
parents, final genomes/scores, ideal and exact accounting. Other fixtures cover
endpoint and duplicate weights, rejected-child ideal updates, scalar ties,
scale normalization, large finite distances,
overflow rejection, nested ownership, configuration rejection before callbacks,
and errors in initialization, offspring evaluation and breeding.
Run `pixi run example-moea-d` for the public API. Tests and examples are native
Mojo and require no ignored reference files.
