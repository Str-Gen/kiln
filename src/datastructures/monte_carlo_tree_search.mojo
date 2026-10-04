"""Bounded scalar UCT for deterministic transitions; see the MCTS contract."""

from std.math import isfinite, log, sqrt, min
from ._optimization_random import _OptimizationRandom


trait MCTSProblem:
    """Indexed legal actions and independent owning state copies.

    All callbacks may raise and mutate bookkeeping, but their returned values
    must depend only on the state and fixed problem data. action_count is
    nonnegative; zero denotes terminal. action_at accepts 0 <= index < count,
    with stable ordering. apply performs a deterministic legal transition on a
    private state. evaluate returns a finite [0,1] terminal/cutoff reward from
    one fixed perspective. maximizing selects that perspective (True) or its
    adversary (False), including extra turns. Callback costs are user-defined.
    No state/action references may escape; errors propagate without rollback
    of problem bookkeeping. See docs/monte-carlo-tree-search.md.
    """

    comptime State: Copyable & Deinitable
    comptime Action: Copyable & Deinitable

    def action_count(mut self, state: Self.State) raises -> Int:
        ...

    def action_at(
        mut self, state: Self.State, index: Int
    ) raises -> Self.Action:
        ...

    def apply(mut self, mut state: Self.State, action: Self.Action) raises:
        ...

    def evaluate(mut self, state: Self.State) raises -> Float64:
        ...

    def maximizing(mut self, state: Self.State) raises -> Bool:
        ...


@fieldwise_init
struct MCTSActionStats(Copyable, Movable):
    """Root action index, visit count and mean fixed-perspective reward.

    Owned O(1) value; only expanded actions appear, in increasing index order.
    """

    var action_index: Int
    var visits: Int
    var mean_reward: Float64


@fieldwise_init
struct MCTSResult[A: Copyable & Deinitable](Copyable, Movable):
    """Owned recommendation and root statistics; no tree views escape.

    action is None if no root edge was explored. Choose most visited edge,
    then best mean for root's perspective, then lowest action index.
    iterations equals the requested budget; nodes includes root; mean_reward
    includes all rollouts, including those with no stored root edge.
    storage_exhausted means expansion was prevented at least once by the cap.
    Copy/storage O(R + action size), where R is expanded root actions; moves
    follow Action. Editing fields does not preserve consistency automatically.
    """

    var action: Optional[Self.A]
    var root_actions: List[MCTSActionStats]
    var iterations: Int
    var nodes: Int
    var mean_reward: Float64
    var storage_exhausted: Bool


@fieldwise_init
struct _MCTSNode(Copyable, Movable):
    var parent: Int
    var action_index: Int
    var first_child: Int
    var last_child: Int
    var next_sibling: Int
    var expanded: Int
    var visits: Int
    var mean: Float64


def _mcts_count[P: MCTSProblem](mut problem: P, state: P.State) raises -> Int:
    var count = problem.action_count(state)
    if count < 0:
        raise Error("action count must be nonnegative")
    return count


def monte_carlo_tree_search[
    P: MCTSProblem
](
    mut problem: P,
    initial: P.State,
    *,
    seed: UInt64,
    max_iterations: Int,
    max_nodes: Int,
    max_depth: Int,
    exploration: Float64 = 1.4142135623730951,
) raises -> MCTSResult[P.Action]:
    """Run fresh UCT search with uniform random rollouts and bounded storage.

    Require iterations>=0, nodes>=1, depth>=0, finite exploration in [0,1e6].
    Validate these before callbacks. Zero iterations returns an empty result
    with one root and zero mean, without callbacks. Zero depth evaluates only
    the initial state; terminal states do likewise. Each iteration evaluates
    exactly once after at most max_depth transitions, expanding at most one
    edge. Expansion uses increasing action indices; UCT ties use the earliest
    child. Full partial nodes roll out without extending the tree; fully
    expanded nodes still use UCT. No eviction, transpositions or tree reuse.

    initial is borrowed unchanged; problem bookkeeping may mutate. State
    copies must be independent. Return owned snapshots; no invalidation.
    For I iterations, N stored nodes, depth D and largest child count K,
    time O(I*(1+D*(1+K))+N), plus callbacks/copies/destructors and random
    rejection draws (expected O(1) per draw, no finite worst-case bound).
    Reserved metadata O(min(max_nodes,I+1)), plus one state and transient
    actions, result and callback memory. See contract for cap bias and bounds.
    """
    if max_iterations < 0 or max_nodes < 1 or max_depth < 0:
        raise Error("require iterations >= 0, nodes >= 1, depth >= 0")
    if not isfinite(exploration) or exploration < 0 or exploration > 1e6:
        raise Error("exploration must be finite and in [0, 1e6]")
    var capacity = min(max_nodes - 1, max_iterations) + 1
    var nodes = List[_MCTSNode](capacity=capacity)
    nodes.append(_MCTSNode(-1, -1, -1, -1, -1, 0, 0, 0.0))
    var random = _OptimizationRandom(seed)
    var exhausted = False
    for _ in range(max_iterations):
        var state = initial.copy()
        var node = 0
        var depth = 0
        while depth < max_depth:
            var count = _mcts_count(problem, state)
            if count == 0:
                break
            if nodes[node].expanded < count:
                if len(nodes) == capacity:
                    exhausted = True
                    break
                var index = nodes[node].expanded
                var action = problem.action_at(state, index)
                problem.apply(state, action)
                var child = len(nodes)
                nodes.append(_MCTSNode(node, index, -1, -1, -1, 0, 0, 0.0))
                var last = nodes[node].last_child
                if last == -1:
                    nodes[node].first_child = child
                else:
                    nodes[last].next_sibling = child
                nodes[node].last_child = child
                nodes[node].expanded += 1
                node = child
                depth += 1
                break
            var maximize = problem.maximizing(state)
            var child = nodes[node].first_child
            var chosen = child
            var best = Float64(-1)
            var parent_log = log(Float64(nodes[node].visits))
            while child != -1:
                var exploitation = nodes[child].mean
                if not maximize:
                    exploitation = 1.0 - exploitation
                var score = exploitation + exploration * sqrt(
                    parent_log / Float64(nodes[child].visits)
                )
                if score > best:
                    best = score
                    chosen = child
                child = nodes[child].next_sibling
            var action = problem.action_at(state, nodes[chosen].action_index)
            problem.apply(state, action)
            node = chosen
            depth += 1
        # Rollout shares the root-relative horizon; cycles cannot run forever.
        while depth < max_depth:
            var count = _mcts_count(problem, state)
            if count == 0:
                break
            var action = problem.action_at(state, random.below(count))
            problem.apply(state, action)
            depth += 1
        var reward = problem.evaluate(state)
        if not isfinite(reward) or reward < 0 or reward > 1:
            raise Error("reward must be finite and in [0, 1]")
        while node != -1:
            nodes[node].visits += 1
            nodes[node].mean += (reward - nodes[node].mean) / Float64(
                nodes[node].visits
            )
            node = nodes[node].parent
    var stats = List[MCTSActionStats](capacity=nodes[0].expanded)
    var recommendation = Optional[P.Action]()
    var child = nodes[0].first_child
    if child != -1:
        var maximize = problem.maximizing(initial)
        var chosen = child
        while child != -1:
            stats.append(
                MCTSActionStats(
                    nodes[child].action_index,
                    nodes[child].visits,
                    nodes[child].mean,
                )
            )
            var better = nodes[child].mean > nodes[chosen].mean
            if not maximize:
                better = nodes[child].mean < nodes[chosen].mean
            if nodes[child].visits > nodes[chosen].visits or (
                nodes[child].visits == nodes[chosen].visits and better
            ):
                chosen = child
            child = nodes[child].next_sibling
        recommendation = problem.action_at(initial, nodes[chosen].action_index)
    return MCTSResult[P.Action](
        recommendation^,
        stats^,
        max_iterations,
        len(nodes),
        nodes[0].mean,
        exhausted,
    )
