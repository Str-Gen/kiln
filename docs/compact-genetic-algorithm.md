# Compact genetic algorithm

`compact_genetic_algorithm[Objective: CompactGAObjective]` is a CPU scalar,
pure Mojo estimation-of-distribution minimizer over `DynamicBitSet` genomes.
It learns independent Bernoulli probabilities instead of retaining a population.
UMDA and models of interactions between bits remain future work. This is a
heuristic with no global-optimum, convergence-time or speedup guarantee.

## API and stopping contract

The objective implements `evaluate(mut self, candidate: DynamicBitSet) raises
-> Float64`. It borrows a possibly empty candidate and returns a finite score.
Lower is better; negate a maximization objective. Objective types are specialized
at compile time. Counters may mutate, but repeatable scores must depend only on
the candidate and fixed problem data. Errors propagate immediately; completed
objective side effects are not rolled back. NaN and infinite scores raise.

Arguments are `dimension`, required keyword `seed: UInt64` and
`max_evaluations`, and optional keywords:

| Argument | Default | Valid values |
|---|---|---|
| `virtual_population_size` (K) | 50 | Integer 1 through 2^52 |
| `probability_margin` (m) | 0 | Finite 0 through 0.5 |
| `target_score` | None | Finite Float64 when present |

Dimension must be nonnegative and the probability buffer byte count must fit
`Int`; the budget must be positive. All argument validation precedes objective
calls. Allocation can still fail for impractically large accepted dimensions.
K controls the update size, not an allocated population; its upper limit keeps
1/K at least as large as floating-point spacing throughout [0,1]. Non-power-of-two updates
are rounded Float64 arithmetic, not an exact rational lattice.

`CGAResult` owns `candidate`, `score`, `probabilities`, `evaluations`,
`iterations` and `termination`. The candidate is the **first** lowest-scoring
point evaluated. The probabilities are the final model, not the returned
candidate and not a restart checkpoint. Iterations count complete pairs,
including ties and identical points. Termination is `"evaluation_budget"` or
`"target_reached"`. Copies are independent; caller edits need not preserve
consistency among result fields. No borrowed views escape.

Every successful evaluation counts, including duplicates and empty genomes.
Check the target after every evaluation; it takes precedence over budget
exhaustion. Complete the model update before checking the second member's
target. Stopping after the first member, including an odd budget, leaves that
pair unapplied. Thus `iterations == evaluations // 2`. Dimension zero still
uses the evaluation budget unless a target is reached. No extra evaluations
are used to score the result or detect convergence.

## Algorithm and invariants

Initialize each probability to 1/2. Draw the first candidate in increasing bit
index order, evaluate it, then draw and evaluate the second from the unchanged
model. Select the lower score; the first sample wins ties. For each differing
bit add 1/K if the winner has a one, subtract 1/K otherwise, and clamp to
[m,1-m]. Equal bits leave their frequency unchanged. Discard the samples after
the update, retaining only the best evaluated snapshot.

The model starts within the margin interval, and the clamped update preserves
that invariant. Selection determines the sign of each change, increasing the
chance of reproducing the winner's differing bit. An induction over evaluations
shows the best snapshot and score match the earliest minimum in the observed
sequence. The loop checks its budget before every call and increments once,
so it cannot exceed the requested budget. The pair parity determines exactly
when the model changes, establishing prefix consistency across budgets.

With m=0, probabilities can reach absorbing zero/one values and lock out useful
solutions. A positive margin can retain exploration, but this independent-bit
model cannot learn dependencies. m=0.5 fixes the distribution at uniform;
K=1 permits immediate clipping. Tied scores still update toward the first
sample; the algorithm does not freeze on a flat objective.

Sampling reuses the existing DE Philox adapter: one `Random[].step()` per bit,
combine its first two UInt32 words high-first, take the upper 53 bits and scale
by 2^-53, then compare strictly with the frequency. Even fixed probabilities
consume a draw. This finite grid approximates Bernoulli sampling; sufficiently
small positive margins may round away at the upper endpoint and do not ensure
ideal mathematical full support. Reproducibility is scoped to identical inputs,
objective, compiler and floating-point settings, not arbitrary future releases.
No global random state is used.

## Bounds, foundations and overlap

For dimension D and B evaluations, worst-case solver work is O(B(D+1)) plus
objective costs. Each call samples D bits; each complete pair scans D bits;
recording an improvement copies ceil(D/64) words. The probability list is
reserved once and the solver retains a constant number of bitsets, giving
O(D+1) auxiliary and output memory, independent of K and B. Copying a result
costs O(D+1); moving it is O(1). Bounds assume constant-time scalar operations
and allocation cost proportional to allocated storage; objective storage is
separate. There is no rejection-sampling loop and no SIMD implementation.

CLRS, *Introduction to Algorithms*, fourth edition, Chapter 5 provides the
randomized-algorithm foundation; cGA itself is not a CLRS algorithm. The user
supplied [Krejca–Witt overview, v1, §2.2.1 Algorithm 5](https://arxiv.org/html/1806.05392v1)
provides the algorithmic reference. This implementation specifies minimization,
first-sample ties, optional margins, finite arithmetic and call-level stopping.
No external implementation or textbook code is copied.

Inspected Mojo 1.1.0 collection/algorithm sources offer List, Optional and a
compile-time-sized BitSet, but no EDA in those inventories. Reuse List and the
library's runtime-sized DynamicBitSet. Seeded Philox reuse follows the existing
DE helper. No suitable Boost EDA counterpart is identified; external comparison
is deferred. See [reference provenance](references.md#compact-genetic-algorithm).

## Validation

Run `pixi run test-compact-genetic-algorithm` and
`pixi run example-compact-genetic-algorithm`. Both are included in the aggregate
test/example tasks. Full acceptance also runs `pixi run fmt`, `pixi run test`
and `pixi run build`, with the unchanged Mojo 1.1.0 pin and lockfile.

The native independent model keeps integer frequencies on an eighths grid and
compares integer random draws to integer thresholds. It checks every sampled
bit, best candidate/score, probability and counter for budgets 1–19, dimensions
0/1/13/63/64/65, three seeds and both weighted and tied objectives. Additional
tests cover first/second target stops, target precedence, K limits, absorbing
boundaries, positive/fixed margins, independent result copies, invalid inputs,
non-finite scores and errors during both members of later pairs. Four fixed
seeds reach the 32-bit OneMax optimum within 4000 calls; this regression check
is not a quality ranking or general convergence claim. No benchmark is claimed.
