# Monte Carlo tree search

`monte_carlo_tree_search(problem, initial, seed=..., max_iterations=...,
max_nodes=..., max_depth=..., exploration=sqrt(2))` provides scalar UCT search
for deterministic sequential decisions. `MCTSProblem` specializes associated
`State` and `Action` types at compile time. See the runnable
[take-away game](../examples/take_away.mojo): `pixi run example-take-away`.

## Problem and ownership contract

State and Action are `Copyable & Deinitable`; state copies must be independent.
The solver borrows the initial state, copies it once per simulation, and applies
moves to that private copy. It mutates problem bookkeeping and returns owned
results. No borrowed views or node handles escape; there is no invalidation API.
Callback side effects are not rolled back on failure. Callback exceptions
propagate, and the partially built search is discarded.

- `action_count(state)` returns a nonnegative legal action count; zero denotes
  terminal. Negative counts raise. There is no separate terminal callback.
- `action_at(state, index)` returns an owned legal action for a zero-based index
  strictly below that count. Indices/order must be stable for the same state.
  Indexed enumeration avoids retaining potentially enormous action lists.
- `apply(mut state, action)` performs a deterministic transition. It must retain
  legality and may not mutate aliases of the input state. Replaying the same
  path must produce the same state; stochastic transitions are unsupported.
- `maximizing(state)` is true when the acting player seeks to maximize the
  fixed-perspective reward, false when it seeks to minimize it. Always return
  true for single-agent maximization. Extra turns need no special handling.
- `evaluate(state)` returns a finite Float64 reward in **[0,1]**, including at
  nonterminal depth cutoffs. The perspective remains the same throughout the
  search, even on an opponent's turn. Nonfinite/out-of-range values raise.
  Reward scaling and cutoff heuristic quality are the caller's responsibility.

Callbacks may maintain counters but must otherwise depend only on state and
fixed problem data. The library cannot check these semantic requirements.
Each callback's time and working memory are problem-specific. No intermediate
reward or discount is added by the solver: accumulated reward can be represented
in State and normalized by `evaluate`. This first version excludes stochastic
MDPs, chance nodes, multiplayer utilities, transpositions and tree reuse.

## Search and resource limits

Require `max_iterations >= 0`, `max_nodes >= 1` (including the root),
`max_depth >= 0`, and finite `0 <= exploration <= 1e6`; validate these before
any callback. The upper exploration limit keeps the Float64 UCT arithmetic
finite for representable Int visit counts. Each successful iteration evaluates
exactly once and performs at most `max_depth` transitions from the root.
Terminal states stop immediately. A zero depth evaluates the initial state.
Zero iterations invokes no callbacks and returns one root, no action or root
statistics, zero mean and `storage_exhausted=False`.

Selection replays stored edges from a fresh state copy. Expand the lowest
unexpanded action index, at most one node per iteration, then roll out uniformly
until terminal or the common root-relative depth limit. Every stored child has
at least one sample before it can participate in UCT. At fully expanded nodes,
select the largest

```
Q + exploration * sqrt(log(parent_visits) / child_visits)
```

where Q is the child's mean reward for maximizing turns and `1-mean` for
minimizing turns. Exact ties keep the earliest (lowest-index) child. Backup
increments visits and updates the running mean on every stored ancestor,
including root. Reward is **never** flipped during backup.

Metadata capacity is reserved once as `min(max_nodes, max_iterations+1)`
(computed without overflowing the addition). No state or action is retained
in the tree: nodes store parent/child/sibling indices, action indices and
statistics. Once full, a partially expanded node starts a uniform rollout;
fully expanded nodes continue UCT selection. Nothing is evicted. Cycles remain
bounded by depth because there is no recursive search or graph traversal.

**Cap bias:** a root with more legal actions than available nodes may retain
only its initial action prefix. Later simulations contribute to the root mean
but do not create statistics for missing root edges. They cannot change the
recommendation among those missing actions. Provide at least one node per
root action plus the root, and enough iterations to expand those actions,
for complete root coverage. With `max_nodes=1`, rollouts run but the returned
action is `None`. `storage_exhausted` reports that the cap prevented expansion,
not merely that the final node count equals capacity. A cap hit does not end
iterations early. Finite depth/storage can prevent finding the optimal move;
no convergence, solution-quality ranking, or speed advantage is promised.

## Result and bounds

`MCTSResult[Action]` holds `action: Optional[Action]`, `root_actions`,
`iterations`, `nodes`, `mean_reward` and `storage_exhausted`. Recommendation:
most visits, then better mean for the root's perspective, then lowest action
index. It differs from selecting purely by empirical mean. No explored root
edge means `None`. `root_actions` contains `MCTSActionStats` (action index,
visits, mean reward), ordered by index and excluding unexpanded actions.
The root mean includes all simulations. Fields are mutable snapshots; caller
edits do not preserve their mutual consistency. Copying costs O(R + action
copy cost), where R is expanded root degree; moving follows Action's move cost.
Each statistics record is a constant-size owning value.

Let I be iterations, D depth, K largest stored child degree, and
C = min(max_nodes, I+1). Excluding callbacks, state/action lifecycle costs and
random rejection sampling, time is O(I*(1+D*(1+K))+C): each step scans at most
K children and backup follows at most D parent links. Across a selected path,
child scans are also bounded by the stored node count, so this is a conservative
upper bound. Root output takes O(R). Storage is O(C) metadata plus one copied
state, transient actions, O(R) output, and callback working memory; this is a
node/storage bound, not a byte bound on arbitrary user states or callbacks.
List allocation is reserved; indices survive append and no references to List
entries are held across growth. Each appended node has one earlier parent;
therefore backup is acyclic and updates exactly the selected path. Running
means implement the empirical average without an ever-growing reward sum.
Float64 rounding still applies.

Rollouts reuse the local Philox optimizer helper: UInt64 seed, two words per
attempt, unbiased bounded rejection sampling. Expected O(1) attempts per draw;
there is no finite worst-case attempt bound. Expansion/UCT consume no randomness.
Identical deterministic callbacks, configuration, seed, compiler and floating
point mode reproduce results; cross-platform/compiler bitwise parity is not
promised. Use `--fp-mode contract=off` as in the supplied tasks.

## Foundation and validation

CLRS, *Introduction to Algorithms*, fourth edition, §10.3 supplies rooted-tree
representation invariants and Chapter 5 supplies randomized-analysis context;
UCT itself comes from Kocsis and Szepesvári's 2006 paper, not CLRS. See
[references](references.md#monte-carlo-tree-search) for the source and scope.
Mojo 1.1.0 collections/algorithm exports provide storage and scalar building
blocks; no MCTS API was identified there. Reuse owning List/Optional and the
existing Philox adapter. No suitable Boost counterpart is identified; external
comparison is deferred, with no alternative foreign implementation introduced.

`pixi run test-mcts` checks a flat independent UCB oracle against every selected
action; exhaustive take-away minimax for both perspectives; independent random
draws; equal-score ties; terminal and empty-budget cases; owning List states
and String actions; independent result copies; partial/full storage caps;
repeatability; cycles, depth and evaluation budgets; invalid parameters,
invalid rewards and callback errors. The game fixture is a deterministic
regression, not a statistical assertion that MCTS always solves games.
Run `pixi run fmt`, `pixi run test`, `pixi run build`, and the example.
