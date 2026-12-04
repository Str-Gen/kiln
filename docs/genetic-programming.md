# Expression-tree genetic programming

`ExpressionTree`, `GPNode`, `GPObjective`, `GPResult`, and
`genetic_programming` provide a CPU scalar, pure Mojo subsystem
for symbolic regression. The example fits `x*x+x`; fitness is supplied through
a compile-time objective trait. This first version has arithmetic expressions,
not statements, Boolean rules, user-defined functions, typed grammars, automatic
subroutines, or a compiler/JIT. These are possible later extensions.

## Trees and execution

Construct `ExpressionTree` from a `List[GPNode]` or an immutable span in prefix
order. The constructor copies the tokens and keeps no input borrow.
`GPNode(operation, value=0, variable=0)` supports these operations.

| Operation | Meaning | Arity |
|---|---|---|
| `GPNode.CONSTANT` (0) | finite Float64 constant | 0 |
| `GPNode.VARIABLE` (1) | nonnegative input index | 0 |
| `GPNode.ADD` (2) | left + right | 2 |
| `GPNode.SUBTRACT` (3) | left - right | 2 |
| `GPNode.MULTIPLY` (4) | left * right | 2 |
| `GPNode.DIVIDE` (5) | protected left / right | 2 |

Unused token fields are ignored. Empty, incomplete, multiple-root or unknown-op
streams, nonfinite constants, and negative variable indices raise. A terminal
has depth zero. All construction, traversal and execution in the library are
iterative, so a deep user-created tree does not consume recursive call frames.

`evaluate(inputs)` borrows a list or immutable span. Constant trees accept
empty inputs. Missing or nonfinite **referenced** inputs raise. Division
returns 1 when `abs(right)<=1e-12`. Any nonfinite arithmetic intermediate becomes
0. These protected operations are deliberate GP semantics, not ordinary real
arithmetic: algebraic rewriting can change results. Finite inputs and validated
constants therefore produce finite outputs. A user's fitness aggregation must
still avoid overflow; the example caps squared residuals.

`size()` and `depth()` are O(1). Construction, copy, `nodes()` and evaluation
are O(n) time and space. `nodes()` returns an independent prefix snapshot.
`nodes_view()` borrows the same tokens read-only in O(1) time and space. The
origin ties the span to the tree until its last use.
`subtree(index)` returns an independent O(k) copy of the k-node subtree;
`replace_subtree(index, replacement)` returns an independent tree in O(n+m)
time/space for n original and m replacement nodes. Invalid indices raise.
These copy operations leave inputs intact.
Indices belong to a particular snapshot and do not track edits. Manual subtree
replacement has no implicit growth limit; evolution enforces explicit limits.
Token construction/copy uses O(1) time/space; tree moves use O(1).

Validation scans backward and replaces two complete child depths with their
parent depth; exactly one remaining depth proves a single complete tree.
Evaluation uses the same ordering with values. Forward subtree scanning starts
with one required slot; terminals consume one and functions consume one then
introduce two. Its first zero is the unique subtree boundary. Replacing one
complete subtree with another preserves the grammar. CLRS fourth edition
§10.1 (stacks) and §10.3 (rooted-tree representations) inform these invariants;
GP evolution itself is not a CLRS algorithm.

## Evolution contract

`genetic_programming(objective, variable_count, seed=..., max_evaluations=...)`
minimizes finite Float64 fitness. Defaults: population 40, node limit 127,
edge-depth limit 8, tournament size 3, crossover probability 0.8, mutation
probability 0.2, no target. Variables may be zero; population must be at least
2, budget at least population, node limit at least 1, depth nonnegative, and
tournament size positive. Probabilities must be finite in [0,1], and an optional
target must be finite. Unrepresentable tree/population storage sizes are rejected
(conservative byte-count checks, not a guarantee of available RAM). Invalid
configuration raises before objective calls.
Objective exceptions propagate; nonfinite fitness raises. Objective state may
change (e.g. counters), but cached elite scores require deterministic fitness
from the expression and fixed objective data.

Initialization grows random trees within both limits. Functions are uniformly
selected from the four binary operators; terminals choose a variable or a
constant with equal probability when variables exist. Constants are uniform
in [-1,1); variable indices are uniform. Growth is a depth-first prefix walk:
choose a function with probability 0.5 only if depth and remaining node slots
allow both children. One slot is reserved for each pending node. This is bounded
grow initialization, not ramped half-and-half.

Each later generation keeps the first globally best expression and cached
score as one elite, then produces P-1 offspring from the previous population:

1. Select a parent by T independent uniform tournament draws with replacement;
   strictly smaller score wins, so the first draw wins ties.
2. Draw crossover probability. On success select a donor by another tournament,
   draw a uniform node from the child and donor, and replace that child subtree.
3. Draw mutation probability. On success draw a uniform child node and grow a
   new random tree using the configured limits, then replace that subtree.
4. Each replacement is accepted only if the result meets **both** limits;
   otherwise retain the pre-operation child. There is no retry. Mutation acts
   on the accepted crossover result, or the original child if crossover failed.
5. Evaluate once, update the global best only on strict improvement, then check
   target followed by budget. Unchanged children are still evaluated.

Initialization also checks stopping after each evaluation, so target success
may return before a full initial population exists. Without a target/error,
exactly B objective calls occur. `generations` counts complete P-1 offspring
batches, excluding initialization and a partial final batch. `GPResult` owns the
first best evaluated tree and contains score, evaluations, generations and
`termination` (`target_reached` or `evaluation_budget`). Target takes precedence
if both stopping conditions hold. Result fields are editable snapshots, with
no automatic consistency updates.

RNG is the existing explicit local Philox adapter from differential evolution;
no global state is touched. Bounded-index draws use rejection sampling. Draws
follow the order above, including probability draws at probability 0 and 1.
Growth draws its function coin only when splitting is feasible, its terminal
coin only when variables exist, and its constant/index/operator draw only for
the selected case. Rejected variation still consumes its draws. Identical
seed/configuration and deterministic objective give repeatable trajectories
under the pinned compiler and floating-point flags. Different platforms or
future algorithm versions need not be bit-identical.

For node limit N, population P, budget B and tournament size T, expected time
is O(B*(N+T) + objective costs), auxiliary population memory O(P*N), plus
objective-owned data. Each visit/copy/replacement takes linear time; variation
candidates temporarily have at most 2N-1 nodes. Probability/index sampling has
expected constant cost, but rejection draws have no fixed worst-case bound.
Size/depth caps provide bloat control; there is no automatic parsimony penalty.
The method is heuristic, with no guarantee of improvement or global convergence.
No SIMD implementation or performance comparison is claimed.

## Validation and overlap

Mojo 1.1.0 List owns node/stack/population buffers; the inspected collections
and algorithm exports provide no GP engine. The existing Philox helper is
reused. No Boost GP counterpart is identified, so external comparison is
explicitly deferred; see [references](references.md#genetic-programming).

Run `pixi run test-genetic-programming` and `pixi run example-symbolic-regression`.
Durable tests cover malformed streams, noncommutative operand order, protected
arithmetic, missing inputs, 2,000-edge skewed trees, snapshot ownership,
subtree edits, deterministic seeded trajectories, fitness recomputation by a
separate recursive evaluator, bounds during every objective call, first-best
ties, partial budgets, early targets and invalid fitness/configuration.
A separate scalar-array evolution model also checks the complete terminal-only
evaluation trace across five seeds, including random draw order and elitism.
Small odd/even node limits and depth limits, allocation overflow, and objective
exceptions are covered. Tests exercise multiple objective trait specializations.
Scalar correctness is the baseline; quality observations do not constitute an optimality proof.
