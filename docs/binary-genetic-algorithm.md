# Binary genetic algorithm

`binary_genetic_algorithm[Objective]` minimizes a finite Float64 objective over
runtime-sized `DynamicBitSet` genomes. The scalar CPU baseline implements
selection, one-point crossover, independent bit mutation, and one unchanged
elite per generation. It is a heuristic; reaching a target or exhausting a
budget does not certify optimality. Run `pixi run example-subset-selection`
for a weight-constrained subset example using a finite infeasibility penalty.

## API

Implement `BinaryObjective.evaluate(mut self, candidate: DynamicBitSet)
raises -> Float64`. The objective type is inferred and specialized at compile
time. The genome is an immutable borrow; counters and fixed problem data may
live in the objective. Scores must depend only on the genome and fixed data:
elite scores are cached. Exceptions propagate, and NaN or either infinity
raises immediately. Use finite penalties for infeasible subsets, or negate
finite scores to maximize them. Objective costs are additional to solver costs.

Pass the objective and `genome_size`, with required keywords `seed: UInt64`
and `max_evaluations: Int`. All UInt64 seeds are valid, including zero.

| Option | Default | Contract |
|---|---|---|
| `genome_size` | required | D >= 0; zero is a valid empty subset |
| `population_size` | 40 | P >= 2 |
| `max_evaluations` | required | B >= P |
| `tournament_size` | 3 | T >= 1; sampling with replacement permits T > P |
| `crossover_probability` | 0.8 | finite in [0,1] |
| `mutation_probability` | None | None means 1/D, or zero when D=0; otherwise finite in [0,1] |
| `target_score` | None | optional finite score; stop at best <= target |

Invalid options and overflowing population storage counts raise before any
objective call. Other allocation failures follow stdlib List behavior. Empty
genomes still consume evaluations; one-bit genomes skip the crossover cut.
Probability zero disables its operator; one always applies it. Mutation always
applies after crossover, including when crossover is skipped.

`BinaryGAResult` owns `candidate`, `score`, `evaluations`, `generations`, and
`termination` (`"target_reached"` or `"evaluation_budget"`). It retains no
borrows. Copies own independent storage; editing a field does not update other
fields. Copy/storage costs O(K+1), where K=ceil(D/64); move is O(1).
Only the objective's state is mutated by a run; no public handles are invalidated.

Initialization evaluates P random genomes. Thereafter a full generation costs
P-1 evaluations: the elite is neither mutated nor reevaluated. Without a target
or error the solver makes exactly B calls, even for empty genomes or duplicates.
Targets are checked after every evaluation, including initialization; target
attainment takes precedence on the last permitted call. `generations` counts
complete offspring batches, excluding initialization and partial batches.
B=P performs initialization only. Early termination returns the best of all
evaluations, including an uncommitted partial generation.

## Algorithm, ties, and invariants

1. Initialize bits in increasing index order with independent `unit() < 0.5`
   draws; evaluate genomes in population order.
2. Begin each generation with an unchanged copy of the first best evaluated
   genome and its cached score in slot zero. Preserve all parents until the
   generation completes.
3. For each of P-1 offspring, run two tournaments. Each draws T parent indices
   uniformly with replacement. Strictly smaller scores win; ties preserve the
   first draw. The two selected parents may coincide.
4. Draw one crossover uniform. If it is below CR and D>1, draw one uniform cut
   from 1..D-1. Copy the first parent's prefix and second parent's suffix.
   Otherwise use the first parent entirely; no cut draw occurs.
5. Draw one mutation uniform per logical bit, even at probability endpoints;
   flip iff it is below the mutation probability. Evaluate this single child.
6. Retain the first genome attaining each strictly smaller best score. Replace
   the parent population only after all offspring are evaluated.

All candidates have exactly D bits and retain DynamicBitSet's zero padding
invariant because only its public setters are used. Crossover and mutation
preserve the binary domain. Finite-score checks make comparisons well defined.
Inductively the elite equals the first global minimum observed so far, so the
population minimum cannot worsen between completed generations. Offspring can
be worse than their parents and are still admitted. All tournaments see the
previous generation, never earlier offspring from the current generation.
Checking the budget after every call prevents overshoot. These invariants
establish representation and bookkeeping correctness, not convergence.

## Randomness and bounds

A call-local Mojo 1.1.0 `std.random.Random[]` uses Philox's default ten rounds,
zero offset/subsequence and the explicit seed. Shared private optimizer code
combines `step()[0]` as the high 32 bits and `step()[1]` as the low 32 bits,
discarding the other lanes. A unit draw uses the high 53 bits times 2^-53.
Bounded draws reject values below `(0-n) % n` in wrapping UInt64, then reduce
modulo n. Under uniform raw draws this is unbiased and takes constant expected
draws; it has no fixed worst-case draw bound. No cryptographic claim is made.

Replay requires identical inputs, objective, compiler, target and FP settings.
Larger budgets preserve evaluation prefixes. No cross-version/architecture
bitwise promise is made. Test/example tasks disable FP contraction and do not
use fast-math settings that discard finite/NaN semantics.

Initialization costs O(P(D+1)); each child costs expected O(D+T+1), plus its
objective cost. Copying one elite and allocating two reserved population
buffers per generation costs O(P+K), including metadata. Since P>=2, a full
generation produces P-1 children and B>=P covers the final partial batch's
allocation. Total expected work is O(B(D+T+1) + sum(objective costs)). Random
rejection prevents a finite worst-case draw bound. Allocation cost follows
stdlib assumptions; no elapsed-time measurement establishes these bounds.
Parents, children, scores, and best/trial snapshots use O(P(K+1)) live storage.
Objective-owned data/logs are additional. No SIMD or performance claim is made.

## Foundation and validation

CLRS, *Introduction to Algorithms*, **fourth edition Chapter 5**, provides the
starting framework for randomized algorithms and expected costs. It is not a
source for this genetic algorithm. No suitable Boost counterpart is identified;
external design/performance comparison remains deferred, as recorded in
[references](references.md#binary-genetic-algorithm). No other external
implementation is substituted.

Inspected pinned Mojo 1.1.0 collection and algorithm exports list no genetic
optimizer. Stdlib BitSet has compile-time inline capacity; this API reuses the
library's runtime-sized DynamicBitSet, plus stdlib List, Optional, and Random.
Objective traits provide compile-time specialization without introducing a
population framework or pluggable operator hierarchy.

`pixi run test-binary-genetic-algorithm` is part of `pixi run test`. Its native
Boolean-list model independently selects elites, builds tournament draw lists,
and constructs crossover prefixes/suffixes; it compares every evaluated genome
and the first minimum. Cases cover D=0,1,2,13,63,64,65,129; P=2..5; tournaments
larger than P; probability endpoints and interior values; full/partial budgets;
empty defaults; target/budget precedence; ties; seed replay and budget prefixes;
owned copies; invalid options; non-finite scores; and objective exceptions.
Tests and examples need no contents from ignored work directories.
