# Scalar NSGA-II

`nsga_ii` minimizes multiple objectives over a caller-provided population of
copyable, deinitializable genomes. `NSGAProblem` supplies its `Genome` associated
type, `evaluate`, and `breed`. This separates domain-specific feasibility,
crossover and mutation from reusable Pareto selection. The integer example
uses midpoint crossover and bounded mutation; callers can use owned binary or
continuous genomes without changing the solver. The existing DE implementation
established owning populations, explicit Philox seeds and counted evaluations;
this addition establishes independently tested multiobjective selection.

## Contract

- Require at least two initial genomes, a positive objective count and an
  evaluation budget at least as large as the population. Validate these before
  any callback. Empty input is an error. Initial genomes are copied.
- Every evaluation returns exactly M finite Float64 minimization scores.
  Invalid scores and callback errors propagate immediately; callback side
  effects are not rolled back. Feasibility is the policy's responsibility.
  Negate scores to model maximization, subject to finite-score validation.
- Evaluate each initial genome once. Binary tournaments draw two indices with
  replacement, prefer lower nondomination rank, then larger crowding distance,
  then smaller population index. Each child gets a fresh UInt64 seed from the
  solver stream. The same parent may win both tournaments.
- Generate up to P children using the unchanged parent population and ranking.
  Rank parents plus children, then retain the best P by rank, descending
  crowding, and combined index. Parents precede children, so exact selection
  ties favor parents. A final partial batch undergoes the same selection.
- Recompute ranks and crowding on survivors for the next tournament and returned
  result. `generations` counts selections, including a partial final batch.
  `evaluations` is exactly the requested budget on successful return.
- `NSGAResult` owns population, score and ranking snapshots; rank-zero entries
  form the returned population's nondominated set. Duplicates are retained.
  This is not an archive of every evaluated point or a global Pareto guarantee.
  No references escape, and inputs remain unchanged. Copying is deep according
  to the genome's Copyable implementation; callers must provide value semantics
  if their genome contains shared mutable external state.

`pareto_ranking` is also public. Empty scores return empty arrays. Otherwise
rows must have the same positive length and finite values. A dominates B iff
A is no worse on every objective and strictly better on at least one. Rank zero
has no dominators; successive ranks remove previous fronts. Equal rows never
dominate each other. Each front is sorted by objective then original index.
Constant objectives contribute zero, including on singleton fronts. For each
nonconstant objective the first and last sorted entries receive infinity;
interior entries accumulate normalized neighbor gaps. Among duplicate extrema,
only the first/last sorted entries receive that endpoint contribution. This
explicit degeneracy convention avoids arbitrary infinite crowding for wholly
constant objectives. Exact remaining ties prefer the original index.

If high-low overflows, halve both endpoints and neighbors before subtracting.
This keeps normalization finite for opposite-sign extreme finite scores.
Small normalized gaps may round to zero; distances use ordinary Float64
rounding. Reproducibility requires the same policy, inputs, seed, compiler and
floating-point settings; tests/examples disable contraction. Objective values
should depend only on the genome and fixed problem data, though counters may
mutate. Stochastic or state-dependent objectives do not get reevaluated.

## Invariants and costs

CLRS, *Introduction to Algorithms*, fourth edition, §2.1 supplies the
insertion-sort invariant used for objective and survivor ordering; Chapter 20
supplies the graph-processing foundation. NSGA-II itself is not a CLRS
algorithm. A dominance edge always connects a better point to a worse point,
so strict dominance is acyclic. Counts initially equal incoming edge counts.
Removing a front decrements precisely its outgoing edges; newly zero counts
therefore form the next front. This proves the rank layering. Sorting survivors
by rank preserves all better fronts before crowding truncates the boundary
front, which establishes elitist environmental selection.

For N score rows and M objectives, pairwise dominance costs O(MN²), each edge
is processed once, and front insertion sorts cost at most O(MN²). Ranking uses
O(N²+N) auxiliary space in addition to O(MN) borrowed scores. Crowding/rank
outputs use O(N). Survivor ordering costs O(P²). Per batch ranking costs
O(MP²), including the survivor rerank; persistent and temporary scores/genomes
use O(MP + P² + PG) storage for fixed-size G genomes. Add callback costs and
copy costs for actual genome sizes. Over B evaluations, time is
O((1+ceil((B-P)/P))*MP² + (P+B)G + sum(callback costs)) when G is a constant
per-genome copy cost; equivalently population copying is O((P+B)G).
Unbiased tournament-index rejection sampling has expected O(1) draws and no
finite worst-case draw bound; the ranking bounds are worst-case. There is no
SIMD or measured speed claim. `ParetoRanking` copy/storage is O(N), move O(1);
result copy is O(PM+PG), result move O(1).

## Validation and overlap

`pixi run test-nsga-ii` tests 200 deterministic matrices (0–18 rows, 1–4
objectives, duplicates and negative scores) against an independent repeated
front-removal model. Hand-calculated fronts verify crowding and extreme finite
ranges. Budget sweeps test initialization-only, full and partial generations,
repeatability, score/genome consistency and endpoint survival. Owned List
and scalar Int genomes exercise both specializations, deep copies, malformed
outputs, invalid parameters and callback propagation. The maintained example
is `pixi run example-nsga-ii`; both tasks are integrated into aggregate tasks.

The pinned Mojo 1.1.0 collection exports provide List ownership; the inspected
algorithm exports contain functional/vectorized building blocks, not an
NSGA-II solver. This implementation reuses the DE module's explicit Philox
random helper. No suitable Boost NSGA-II counterpart has been established;
external implementation comparison remains deferred. Native tests need no
ignored upstream files. See [reference provenance](references.md#nsga-ii).
