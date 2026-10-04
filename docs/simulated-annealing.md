# Simulated annealing

`simulated_annealing` minimizes a finite Float64 objective using one current
candidate and a user-defined neighborhood. It complements differential
evolution for discrete candidates such as schedules and permutations. This is
an owning scalar baseline, with no global-optimum or performance guarantee.

## API and ownership

Implement `AnnealingProblem`, supplying `comptime Candidate` (Copyable and
Deinitable), `evaluate(mut self, candidate) raises -> Float64`, and
`propose(mut self, mut candidate, mut rng: Random[]) raises`. The solver
specializes on the problem type; there is no runtime dispatch. Candidate copies
must be independent values. Scores must depend only on the candidate and fixed
problem data; counters are allowed. Proposal callbacks modify a private copy
and must maintain feasibility. The solver cannot validate arbitrary constraints.
Empty candidates and no-op proposals are valid when the callbacks support them.
Callbacks must not retain candidate references. Their cost is user-defined.

Call with a borrowed initial candidate, explicit UInt64 seed and positive
`max_evaluations`. Options are `initial_temperature=1.0`, `cooling_rate=0.99`,
`minimum_temperature=1e-12`, and optional `target_score`. Require finite
`0 < minimum_temperature <= initial_temperature`, `0 < cooling_rate <= 1`,
and a finite target if supplied. Invalid settings raise before callbacks.
Nonfinite scores raise; callback errors propagate immediately. Callback state
changes already made are not rolled back. Input candidates remain unchanged
under the independent-copy requirement.

`AnnealingResult[T]` owns the earliest best candidate and its score, total
successful evaluations (including initialization), accepted move count
(excluding initialization, including ties), and `termination` string:
`evaluation_budget` or `target_reached`. Target checks include the initial
candidate, and take precedence if the budget is also exhausted. Budget one
performs only the initial evaluation. No views escape or become invalidated.
Result fields are snapshots; caller edits do not maintain score consistency.
Copy and move costs follow T; metadata is constant-sized.

## Transition and invariant

Start with independent current and best snapshots of the initial candidate.
For each remaining evaluation, copy current, propose a neighbor, and score it.
Accept improvements and ties unconditionally. For a worse score with difference
Δ and current temperature T, accept if `log(u) < -Δ/T`. Draw u from
`{1, ..., 2^53}/2^53`. This implements a finite-resolution Metropolis rule;
probabilities below the random grid resolution may be unrepresentable.
This optimization heuristic makes no stationary-distribution claim for
asymmetric user neighborhoods; there is no Hastings correction.

One `Random[].step()` is consumed for acceptance after every successful trial
score, including improving/equal moves. Concatenate words 0 and 1 into a UInt64,
use its upper 53 bits, add one, and scale by 2^-53. Proposals share the same
explicit Philox stream and may consume any number of draws. After each trial,
including rejection, update `T = max(minimum_temperature, T * cooling_rate)`.
Rate one holds temperature constant; underflow in cooling reaches the floor.
The floor prevents division by zero but does not imply convergence.

When finite score subtraction overflows, divide each score by T before
subtracting. Such overflow requires opposite-sign scores, so this fallback
avoids infinity-minus-infinity. Other positive overflow in Δ/T means rejection.
The logarithmic test avoids computing an underflowing exponential. Repeatability
requires identical callbacks, input, seed, compiler, ISA and FP settings;
project tests and the example disable FP contraction. Cross-platform bitwise
reproducibility is not promised.

Invariant: current has its cached finite score; best is the first minimum of
all evaluated candidates. Every strictly better-than-best proposal is also
better than current and hence accepted. Rejections discard the trial without
modifying current; strict best replacement preserves earliest ties. Thus the
returned best is never worse than the initial score. This proves bookkeeping
correctness, not that a finite stochastic run finds an optimum.

## Bounds and foundation

For budget B and candidate copy cost C, solver work is worst-case
O(B*(1+C) + sum(evaluation costs) + sum(proposal costs)), accounting separately
for candidate move/destruction costs if nonconstant. At most B evaluations and
B-1 proposals occur. Constant-many owned candidates require O(S) storage for
candidate size S, plus problem/callback working memory. Variable-size candidates
use maximum encountered size and cost. Arbitrary callbacks may themselves be
unbounded; the solver cannot guarantee their termination. No population or
history is retained by the solver.

CLRS, *Introduction to Algorithms*, fourth edition, Chapter 5 supplies the
randomized-algorithm foundation; simulated annealing is not claimed as a CLRS
algorithm or as an approximation algorithm with a proven ratio. Installed
Mojo 1.1.0 validates List ownership, associated-type traits and `Random[]`.
The pinned stdlib algorithm exports inspected here provide vectorization/map/
tiling building blocks, not this solver; Philox supplies explicit RNG state.
See [reference provenance and comparison gap](references.md#simulated-annealing).

## Validation and example

`pixi run test-simulated-annealing` compares every transition across eight seeds
and budgets 1..44 to a separate exponential-probability model; checks generic
Int and owning List candidates, earliest ties, empty inputs, targets, budgets,
errors, invalid settings, extreme scores and a temperature floor; and checks
four-job permutation searches against exhaustive enumeration over eight seeds.
These fixed workloads are regression evidence, not a general quality guarantee.

`pixi run example-simulated-annealing` swaps jobs on a single machine to minimize
total completion time. This small example has a known shortest-processing-time
solution, making the outcome checkable; constraints in harder scheduling
problems belong in the supplied objective and neighborhood.
