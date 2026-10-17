# Differential evolution

`differential_evolution[Objective]` is a CPU scalar, Float64 minimizer using
classical **DE/rand/1/bin**, uniform initialization, synchronous generations,
and clamped bound repair. It is a heuristic: budget exhaustion and target
attainment do not certify a global optimum. See the runnable line-fitting
example with `pixi run example-differential-evolution`.

## API and ownership

Implement `ContinuousObjective.evaluate(mut self, x: List[Float64]) raises ->
Float64`. The objective type is inferred and specialized at compile time;
there is no runtime operator dispatch. The candidate is an immutable borrow.
Objective state can hold model data or counters; deterministic replay requires
scores to depend only on the candidate and fixed objective data. Objective
exceptions propagate immediately. NaN and either infinity are errors, including
during initialization; callers should use a finite penalty for infeasible points.
The solver does not catch errors and return a misleading partial result.

The required keyword arguments are `seed: UInt64` and `max_evaluations: Int`.
All seeds, including zero and UInt64.MAX, are valid. The remaining options are:

| Argument | Default | Contract |
|---|---|---|
| `population_size` | 40 | P >= 4 |
| `mutation_factor` | 0.65 | finite F in (0, 2] |
| `crossover_probability` | 0.5 | finite CR in [0, 1] |
| `target_score` | None | optional finite Float64; stop when best <= target |

Bounds are borrowed `List[Float64]` inputs with equal nonzero length D. Every
pair must be finite, ordered, and have finite `upper-lower`; fixed coordinates
are allowed. Empty or mismatched bounds, invalid options, budget B < P, and
unrepresentable population storage counts raise before calling the objective.
Allocation failure otherwise follows stdlib List behavior. Bounds remain unchanged.

The owned `DEResult` contains `candidate`, its `score`, `evaluations`,
`generations`, and `termination`. The latter is `"evaluation_budget"` or
`"target_reached"`. Copying the result copies its candidate in O(D); moving is
O(1), destruction/storage O(D). It borrows nothing from inputs or objective.
Its public fields are snapshots; editing one does not recompute the others.

Every objective call counts, including initialization and rejected trials. With
no target reached or error, exactly B calls occur. A target stops immediately,
even in initialization or mid-generation. A target reached on the last permitted
call takes precedence over budget exhaustion. `generations` counts complete
trial sweeps of P candidates; it excludes initialization and partial sweeps.
B=P performs initialization only. Requiring B>=P avoids silently shrinking P.

## Algorithm and invariants

1. Generate each initial coordinate as `lower + u*(upper-lower)`, clamped to
   its interval against rounding. Evaluate in population-index order. Keep the
   first candidate attaining each strictly lower best score.
2. At generation start, preserve the parent population and copy it into the
   survivor buffer. All donors come from the preserved parents.
3. For each target i, draw three distinct ordered indices a,b,c excluding i.
   Form the mutant coordinate `parents[a][j] + F*(parents[b][j]-parents[c][j])`.
4. Draw **one** forced coordinate for the trial. Independently draw a crossover
   uniform for every coordinate, including the forced one. Use the clamped
   mutant when j is forced or u<CR; otherwise retain the target coordinate.
5. Evaluate once. Replace the target's survivor only for a strictly lower
   score; ties preserve parents. Track the first best among all evaluations.
   Commit survivors after the complete sweep, or return the best on termination.

Three donors are sampled by ranks in the remaining sorted index set. This
constructs an ordered sample without replacement rather than retrying duplicate
indices. The independent native model enumerates every admissible triple to
validate trial traces. At CR=0 exactly one coordinate takes its mutant value;
at CR=1 all do. A mutant contribution need not change the numeric value (for
example, in fixed dimensions or a collapsed population).

By induction, initialization is feasible and every trial is feasible: inherited
coordinates are feasible and mutant coordinates are clamped. Finite parents,
positive finite F and finite interval widths cannot produce a NaN in the stated
arithmetic; an overflowing mutant can be infinite and is clamped to a finite
endpoint. Finite-score validation makes strict comparison well defined. Each
parent's score never increases at a committed generation; the best snapshot is
the first minimum among all evaluated candidates, including a partial sweep.
The budget check after each trial, and B>=P before initialization, prevent any
extra objective call. These invariants establish feasibility and bookkeeping,
not convergence to an optimum.

## Randomness, arithmetic, and complexity

Reuse Mojo 1.1.0 `std.random.Random[]` (Philox with its default 10 rounds), local
to the call with explicit seed and default zero offset/subsequence. Each raw
64-bit draw combines `step()[0]` as its high word with `step()[1]` as its low
word; the other two words are discarded. Uniform Float64 uses the high 53 bits
times 2^-53. Bounded integers reject raw values below `(0-n) % n` in wrapping
UInt64, then use modulo n. This removes modulo bias under a uniform raw-word
model. Rejection sampling has constant expected draws under that model but no
fixed worst-case draw count. No cryptographic property is promised.

The same inputs, objective behavior, compiler, target and floating-point options
produce the same run, including evaluation prefixes for larger budgets. This is
not a cross-version or cross-architecture bitwise promise. The test/example
commands use **`--fp-mode contract=off`** for a fixed arithmetic expression order;
avoid fast-math modes that discard finite/NaN semantics.

With budget B, population P and dimension D, initialization costs O(PD), a full
sweep O(PD), and trial/best copies O(D). A partial sweep still copies O(PD) at
its start; because B>=P, total work is O(BD) plus objective costs, in expectation
over bounded-integer sampling. List growth is amortized; population and score
buffers are reserved once. Live solver storage is O(PD), including parents,
survivors, scores and O(D) trial/best buffers. Objective-owned logs/data and
objective computation are additional. Bounds validation is O(D). The result is
O(D). These bounds follow from loops/storage, not elapsed-time measurements.

## Foundation, overlap, and validation

CLRS, *Introduction to Algorithms*, **fourth edition Chapter 5**, supplies the
starting framework for reasoning about randomized algorithms and expected
cost. Differential evolution itself is outside that chapter's algorithms;
its concrete external design target is Boost.Math. See the pinned source,
semantic differences, and reproducible quality comparison in
[references](references.md#boostmath-differential-evolution).

The inspected Mojo 1.1.0 collection/algorithm exports do not provide a DE solver.
List and Optional supply ownership; `std.random.Random` supplies the explicit
PRNG. Runtime-sized Float64 genomes keep the initial API small. Objective types
provide useful metaprogramming immediately. Fixed dimensions, generic genome
traits and pluggable evolutionary operators await a concrete second algorithm
or measured need; no shared population framework is required by this API.

`pixi run test-differential-evolution` is included in `pixi run test`. Tests cover
minimum populations, initialization-only and partial budgets, deterministic
prefixes, best-score/candidate consistency, ownership, fixed/one-dimensional
bounds, extreme finite arithmetic, donor exclusion/distinctness, CR endpoints,
strict tie behavior, synchronous trial traces against an exhaustive independent
model, invalid inputs, objective errors, and target/budget precedence.
Sphere and Rosenbrock run over seeds 0..7, P=30, B=6000, bounds [-3,3]^2,
F=0.65, CR=0.5; all satisfy respective score thresholds 1e-12 and 1e-8.
These are empirical regression cases, not success guarantees for other inputs.
Native tests/builds require no ignored source or comparison files.

No timing, memory-performance, SIMD speedup, or relative optimizer superiority
is claimed. [Binary genetic algorithms](binary-genetic-algorithm.md) are now implemented.
Simulated annealing, then NSGA-II remain later work. Boost counterparts for
these three have not been established; their external comparisons remain deferred.
