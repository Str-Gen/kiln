# NEAT genome machinery

The scalar CPU `neat` module supplies network genomes, historical markings,
structural and weight mutation, homologous crossover, compatibility distance,
and species grouping. It is independent of objective evaluation and selection.
It is a NEAT operator toolkit, not a complete reproduction scheduler: fitness
sharing, offspring quotas, stagnation removal, persistent species identities,
and adaptive species thresholds are not supplied. `examples/neat.mojo` combines
its variation operators with NSGA-II error/complexity selection; grouping there
is diagnostic and does not protect species during selection.

## Representation and ownership

Create one `NEATInnovationTracker(inputs, outputs)` per evolutionary run and
create all initial genomes with `minimal()`. Inputs may be zero; outputs must
be positive. Node IDs initially identify inputs `[0, inputs)`, a constant-one
bias at `inputs`, then outputs. Minimal genomes are disconnected. Hidden nodes
receive monotonically increasing IDs. Connections carry source/target node IDs,
a finite Float64 weight, an enabled flag, and a monotonically assigned
innovation ID. Disabled genes remain in the genotype.

All related genomes must share the same tracker and input/output schema.
Separate trackers are not interchangeable, even if some IDs happen to agree.
Checks detect mismatched dimensions and conflicting observed innovations;
they do not establish provenance for arbitrary independently constructed data.
The tracker is movable, not copyable. Do not directly construct or edit genome
internals (underscore fields). Public snapshots and genome copies are owned;
editing them does not modify their source. The read-only `nodes_view()` and
`connections_view()` borrow a genome in O(1) time and space. Disconnected
genomes yield an empty connection view. Finish using views before mutating,
moving, or replacing the genome. No global random state is used. Seed replay
assumes the same compiler/platform, inputs and operation order; historical IDs
also depend on the order mutations reach the shared tracker.

Connections are sorted by unique innovation ID; node IDs are unique and every
endpoint exists. Only output/hidden nodes can be targets. Self-loops and other
recurrent connections are allowed. Append/insert operations preserve these
invariants. A tracker retains an endpoint-to-innovation mapping and an
original-edge-to-split-node mapping for the whole run. This intentionally
extends the original paper's generation-local reuse of mutation history.

## Operators and execution

- `add_connection(genome, source, target, weight)` adds a new connection or
  re-enables a disabled one with the supplied weight. An enabled duplicate
  returns false and leaves its weight unchanged. Invalid endpoints, input/bias
  targets and nonfinite weights raise before mutation.
- `split_connection(genome, innovation)` disables an enabled edge and inserts
  a hidden node, a unit-weight incoming edge and an outgoing edge carrying the
  original weight. Homologous splits share node/edge IDs. Missing IDs raise;
  disabled edges or splits whose hidden node is already present return false.
  Re-enabling and re-splitting cannot duplicate that historical node.
- `set_weight` changes an existing gene's finite weight; missing IDs raise.
  `mutate_weights(seed, scale)` perturbs every weight (including disabled
  genes) uniformly in `[-scale, scale)`. Scale must be finite and nonnegative.
  Arithmetic overflow raises without changing the genome. Callers choose
  structural mutation candidates/probabilities and random seeds.
- `neat_crossover(a, b, seed=..., equal_fitness=False)` takes `a` as fitter.
  Matching innovations choose either parent's gene with probability 1/2.
  If either matching gene is disabled, the child gene is disabled with
  probability 3/4. Unmatched genes come only from the fitter parent; with
  `equal_fitness=True`, both parents' unmatched genes are retained. All fitter
  nodes, or the node union for ties, are retained, including isolated nodes.
  Parents remain unchanged. Shared historical IDs make matching independent
  of list position or topology size; sorted merge preserves uniqueness.
- `neat_distance` computes `cE*E/N + cD*D/N + cW*mean_weight_difference`.
  Unmatched innovations above the other genome's maximum are excess; the
  remainder are disjoint. N is the larger gene count, except N=1 below 20
  genes. Disabled genes count. No matches means zero weight term; two empty
  genomes have distance zero. Coefficients must be finite and nonnegative;
  nonfinite arithmetic raises. It need not distinguish genomes differing
  only in enabled flags or isolated nodes.
- `neat_species(population, threshold)` returns contiguous integer labels.
  Each genome joins the first representative at distance strictly less than
  the finite nonnegative threshold, otherwise becomes a new representative.
  Representatives stay fixed within this call. Results depend on input order;
  empty input returns empty labels; threshold zero creates singletons.
- `activate(inputs, steps=1)` borrows a list or immutable span. It resets
  output/hidden state to zero, clamps finite inputs and bias, and performs
  `steps>=1` synchronous ticks. Every enabled
  edge reads the previous tick, and each output/hidden node applies `tanh`
  to its weighted sum. Return outputs in their original order. A path of
  length k requires k ticks to transmit information; this is not automatic
  feed-forward settling. Recurrent state does not persist between calls.
  Nonfinite products/sums raise. Splitting can change both delay and function.

## Bounds and correctness foundation

Let V/E be genome nodes/genes (including disabled genes), H historical edges,
S historical split events, P population size and T activation ticks. Primitive
arithmetic is constant time. List storage is owning and geometrically grown;
reported added-storage costs are amortized, with linear individual reallocations.

| Operation | Time | Auxiliary / resulting storage |
|---|---|---|
| Tracker construction | O(1) | O(1) |
| Minimal genome | O(inputs+outputs) | same |
| Genome copy / snapshots | O(V+E) / O(V) or O(E) | same |
| Set weight | O(E) | O(1) |
| Weight perturbation | O(E) | O(E) temporary |
| Add connection | O(V+E+H) | O(1) amortized added |
| Split connection | O(V+E+H+S) | O(1) amortized added |
| Crossover | O(Va+Vb*(Va+Vb)+Ea+Eb) | O(Va+Vb+Ea+Eb) |
| Compatibility distance | O(Ea+Eb) | O(1) |
| Species grouping | O(P²*(Emax+1)) | O(P) |
| Activation | O(V+E*V+T*(V+E)) | O(V+E) |

Historical registry storage is O(H+S), each genome O(V+E). Crossover's node
union uses a linear membership scan. Innovation merge scans each gene once.
Activation resolves node IDs to dense positions once, then scans state/edges
per tick. Species comparisons are bounded by the number of prior
representatives. Genome copying and list insertion costs are included.

CLRS fourth edition §§10.1 and 20.1 provide array/graph representation
foundations; §2.3 motivates sorted merging. NEAT itself is outside CLRS and
uses Stanley and Miikkulainen (2002), §§3.1–3.3, as the algorithmic source.
No external implementation was ported. The inspected Mojo 1.1.0 collection
exports provide List and Dict, but no NEAT genome/history/speciation API;
this implementation uses List and the existing Philox random helper.
No Boost NEAT counterpart has been identified, so external comparison is
deferred. No performance or convergence claim is made.

## Validation

`pixi run test-neat` uses `-O0` to bound compiler time for the assertion-heavy
native suite; the public integration example runs at the compiler default `-O3`.
Tests cover shared innovation IDs, repeated splits, disabled
inheritance, fitter and tied parent handling, seeded replay, snapshot isolation,
species boundaries, empty genomes and populations, zero-input bias networks,
invalid inputs and overflow. A 60-step deterministic mutation/crossover trace
checks distance against a nested-loop model, including the 20-gene normalization
boundary. Synchronous execution is checked against an
independent hand-written recurrence before and after a structural mutation.
`pixi run example-neat` exercises the public genome type as an NSGA-II policy.
The compiler remains exactly Mojo 1.1.0; the existing Pixi lockfile is preserved.

## MAP-Elites selection

`pixi run example-map-elites-neat` uses these same genome operators with a
behavioral archive. A policy owns one shared innovation tracker, evaluates
network quality and behavior, and mutates owned offspring. MAP-Elites retains
one best network per response cell and samples occupied cells uniformly.
See [MAP-Elites](map-elites.md) for the generic policy, archive API, and bounds.
This composition does not require changes to historical markings or replace
species-based reproduction with an implementation of canonical NEAT scheduling.
