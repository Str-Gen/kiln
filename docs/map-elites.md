# MAP-Elites with NEAT

`map_elites` performs sequential, scalar CPU quality-diversity search over a
fixed rectangular grid. Each occupied behavioral cell retains one best observed
candidate; parent selection is uniform over occupied cells. The result is an
archive, not a single winner. This follows the basic MAP-Elites algorithm in
Mouret and Clune (2015), Figure 2 and §3. See [references](references.md#map-elites).
No global-optimum, coverage, convergence, or performance guarantee is claimed.

## Public API

Import from `datastructures` or `datastructures.map_elites`:

- `MAPElitesGrid(lower, upper, bins)` copies equally sized, nonempty lists.
  Every axis needs finite `lower < upper`, a finite positive computed width,
  and `1 <= bins <= 2^53`. The product must fit `Int`. Grid construction does
  not allocate cell storage; the archive does, so choose a feasible cell count.
  `dimensions()` and `cell_count()` return the axis and cell counts.
- `grid.cell_index(descriptor)` borrows a list or immutable span of exactly D
  finite Float64 features.
  It returns `-1` for any finite feature outside the closed bounds. Internal
  intervals are left-closed/right-open; the global upper endpoint belongs to
  the last bin. Axes are flattened with the final axis changing fastest.
  For in-range x, each coordinate is
  `min(Int(((x-lower)/(upper-lower))*bins), bins-1)` using Float64 arithmetic.
  Values near an internal boundary follow this rounded computation, not exact
  real arithmetic. Malformed/nonfinite features raise even when another axis
  lies outside. No silent clipping of out-of-domain candidates occurs.
- `MAPElitesEvaluation(fitness, descriptor)` owns an evaluation record.
  The objective is one finite Float64; the descriptor is a separate vector.
- `MAPElitesArchive[Genome](grid, maximize=True)` creates an empty archive.
  `maximize=False` reverses the fitness comparison. `Genome` must be copyable;
  it need not have a default constructor, ordering, hash, or numeric encoding.
- `archive.insert(genome, evaluation)` returns true for a first occupant or
  strict improvement. Equal fitness keeps the first occupant, including signed
  zero ties. Finite outside-grid candidates return false. Invalid fitness or
  descriptors raise before mutation. Only accepted candidates are copied.
- `size()` counts occupied cells; `coverage()` returns occupied/total cells
  (zero when empty). `contains(cell)` checks occupancy; invalid IDs raise.
  `elite(cell)` returns an owned `MAPElite` snapshot containing cell, genome,
  fitness, and measured descriptor; empty or invalid IDs raise.
  `elite_ref(cell)` borrows the same entry read-only and has the same errors.
  `occupied_cells()` returns owned IDs in first-insertion order, initially an
  empty list. Replacement does not reorder that list.
- `sample(seed)` returns an owned uniformly selected occupied-cell snapshot.
  `sample_ref(seed)` borrows the same selected entry read-only.
  Empty archives raise. Sampling has no persistent RNG state: the same seed
  and archive order replay the choice. Scores do not affect selection odds.
  Finish using either borrowed elite before mutating, moving, or replacing the
  archive.
- `MAPElitesProblem` supplies an associated `Genome` type,
  `evaluate(candidate) -> MAPElitesEvaluation`, and
  `mutate(parent, seed) -> Genome`. Callbacks can raise and update policy state.
  They borrow unchanged inputs; variation returns a new owned child.
- `map_elites(problem, grid, initial_population, seed=..., max_evaluations=...,
  maximize=True)` evaluates caller-generated seeds in their given order, then
  selects and mutates one elite at a time, immediately considering its child
  for insertion. Every evaluated seed/child consumes one budget unit, including
  outside-grid candidates and ties. Initialization counts toward the budget.
  `MAPElitesResult` owns `archive`, `evaluations`, and `accepted`; the latter
  counts both first insertions and strict improvements.

A negative budget, budget below seed count, or positive budget with empty seeds
raises before callbacks. Zero budget with empty seeds returns an empty archive.
If all seeds land outside, the solver returns an empty archive when the budget
is exhausted; otherwise it raises because no parent is available. Callback and
validation errors propagate without returning a partial result. Earlier policy
side effects (such as counters or NEAT history) are not rolled back.

All private underscore fields must be left intact. Grids, archives, evaluations,
and results are owning copyable values; snapshots and copies can be edited
without changing their sources. There are no borrowed views to invalidate.
No removal, rebinning, adaptive resolution, CVT, parallel evaluation, or emitter
scheduler is supplied. The archive API supports externally orchestrated search
and crossover; the built-in solver uses single-parent mutation.

## NEAT integration

`pixi run example-map-elites-neat` evolves `NEATGenome` values using a single
`NEATInnovationTracker` stored in the problem policy. The initial genomes and
all offspring use that same tracker. Mutation perturbs weights, splits edges,
and adds connections, including recurrence. Evaluation measures negative
squared identity-function error, while two behavioral axes measure network
responses to inputs -1 and +1 after four synchronous ticks. Those axes separate
behaviors independently of fitness. The example prints every retained network's
cell, score, responses, and node count.

The existing NEAT public API already supplies the needed owning genomes and
structural operators. MAP-Elites supplies archive selection; NEAT supplies
variation and execution. This does not implement species fitness sharing or a
canonical NEAT reproduction scheduler. See the [NEAT contract](neat.md) for
historical-marking lifetime, recurrent activation, and mutation costs.

The solver uses local Philox draws, with separate fresh seeds for parent
sampling and mutation. Replay requires the same seed, seed order, configuration,
compiler/platform, callback behavior, and mutation history. Evaluation should be
deterministic for meaningful cached elite scores; stochastic policies must
manage their own evaluation/re-evaluation semantics. Thread safety is not
promised for shared mutable policies or archives.

## Invariants, correctness, and bounds

Let D be feature dimensions, C the product of bin counts, K occupied cells,
and B the evaluation budget. A dense array maps each cell to either -1 or an
index into a compact list of owned elites. Each occupied cell has exactly one
list entry and each entry maps back to its cell. New insertion appends and
records the index; replacement changes only that entry. Thus sampling a uniform
compact-list index samples occupied cells uniformly, without scanning empty
cells or favoring high fitness.

Inductively, after every insertion each entry is the earliest candidate attaining
the best accepted fitness in its cell. An empty cell accepts its first candidate;
a strict improvement replaces it; every other candidate leaves it unchanged.
Consequently occupancy never decreases and per-cell quality never worsens.
This is a statement about evaluated candidates, not unseen possible solutions.

| Operation | Time | Storage |
|---|---|---|
| Grid construction/copy | O(D) | O(D) |
| Grid scalar accessors | O(1) | O(1) |
| Cell lookup | O(D) | O(1) auxiliary |
| Empty archive construction | O(C+D) | O(C+D) |
| Size, coverage, contains | O(1) | O(1) |
| Elite snapshot | O(D + genome copy cost) | O(D + genome size) |
| Borrowed elite lookup | O(1) | O(1) |
| Occupied IDs snapshot | O(K) | O(K) |
| Owned sampling | Expected O(1) draws plus snapshot cost | Snapshot storage |
| Borrowed sampling | Expected O(1) draws | O(1) |
| Rejected insertion | O(D) | O(1) auxiliary |
| Accepted insertion | O(D + genome copy + replaced destruction), plus allocation below | New elite storage |
| Archive copy | O(C+D+KD + sum of genome copy costs) | O(C+D+KD + stored genomes) |

List growth adds amortized O(1) moves per new cell, with O(K) individual growth
costs under constant-time element moves. Generic genome move/destruction costs
must be added if not constant. Integer rejection sampling has expected constant
cost under uniform PRNG draws and no finite worst-case draw bound. The solver's
expected bookkeeping time is O(C+D+B(D+1)), amortized over list growth, plus
callback, accepted genome copying, genome moving/destruction, and RNG costs.
It borrows the sampled parent only during variation and retains an owned child
and evaluation. Input seed storage remains caller-owned. Dense indexing may
be wasteful for high-dimensional or mostly empty grids.

CLRS fourth edition §11.1 supplies direct-address-table foundations, §10.1
array storage, and Chapter 5 randomized-analysis foundations. MAP-Elites itself
is outside CLRS. Inspected Mojo 1.1.0 List and collection/algorithm exports
supply the storage primitives but no MAP-Elites API. No Boost counterpart has
been identified; external comparison is deferred, without substituting another
implementation. No external code is ported or required at runtime.

## Validation

`pixi run test-map-elites` covers grid endpoints, internal boundaries, tiny
widths, count/width overflow, NaN/infinity, empty archives, strict ties, negative
fitness, both objective directions, owning List genomes, copy/snapshot isolation,
sampling replay, callback failure, and exact budget accounting. A deterministic
180-insertion trace compares every cell after every step against an independent
full-history scan. The solver is exercised with Int and NEAT genomes; NEAT tests
recompute fitness/descriptors, verify input isolation, and replay structural
mutation with independent trackers. The suite uses `-O0` to bound test compiler
time; the integration example exercises the default optimized build. The exact
Mojo 1.1.0 pin and Pixi lockfile remain unchanged.
