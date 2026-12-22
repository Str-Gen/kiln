"""Sparse resource labels. See docs/blue1/budgeted_shortest_path.md."""

from std.sys import size_of
from .priority_queue import PriorityQueue
from .weighted_graph_algorithms import (
    WeightedEdge,
    _check_weighted_input,
    _weighted_adjacency,
)


@fieldwise_init
struct BudgetedPath(Copyable, Movable):
    """Minimum feasible cost, then resource, with original directed edge IDs.

    Own the witness. O(1+path length) space and copy. No path gives
    reachable=False, both totals zero and no edges. Counts include the
    initial label. Pending counts include duplicates until popped.
    """

    var reachable: Bool
    var cost: Int64
    var used: Int
    var edge_indices: List[Int]
    var settled_labels: Int
    var peak_pending: Int


comptime _Wide = SIMD[DType.int128, 1]


@fieldwise_init
struct _Candidate(ImplicitlyCopyable):
    var cost: _Wide
    var used: Int
    var vertex: Int
    var previous: Int
    var edge: Int


def _before(a: _Candidate, b: _Candidate) -> Bool:
    if a.cost != b.cost:
        return a.cost < b.cost
    if a.used != b.used:
        return a.used < b.used
    if a.vertex != b.vertex:
        return a.vertex < b.vertex
    if a.edge != b.edge:
        return a.edge < b.edge
    return a.previous < b.previous


def budgeted_shortest_path(
    n: Int,
    edges: List[WeightedEdge],
    resource: List[Int],
    source: Int,
    target: Int,
    budget: Int,
) raises -> BudgetedPath:
    """Borrow nonnegative directed costs and per-edge resource amounts.

    Require valid dense vertices, one resource per edge and budget >= 0.
    Zero vertices admit no query. A vertex reaches itself at zero cost.
    Raise on invalid input, storage bounds or a feasible optimum beyond
    Int64. For L settled labels and P generated candidates, time is
    O(V+E+sum of settled outdegrees+P log(P+1)) and space is
    O(V+E+L+peak_pending). L <= V*(budget+1), P <= 1+E*(budget+1).
    """
    _check_weighted_input[nonnegative=True](n, Span(edges))
    if source < 0 or source >= n or target < 0 or target >= n:
        raise Error("budget path endpoint outside graph")
    if len(resource) != len(edges) or budget < 0:
        raise Error("invalid resource list or budget")
    for units in resource:
        if units < 0:
            raise Error("negative resource usage")
    var offsets, indices = _weighted_adjacency(n, Span(edges))
    # Costs are settled in nondecreasing order. A previous settled label
    # dominates exactly when the lowest settled usage is no greater.
    var least = List[Int](length=n, fill=-1)
    var links = List[Tuple[Int, Int]]()
    var pending = PriorityQueue[_Candidate, _before]()
    pending.push(_Candidate(0, 0, source, -1, -1))
    var peak = 1
    while len(pending):
        var label = pending.pop()
        var u = label.vertex
        if least[u] >= 0 and least[u] <= label.used:
            continue
        least[u] = label.used
        var here = len(links)
        if here >= Int.max // (2 * size_of[Tuple[Int, Int]]()):
            raise Error("path label storage exhausted")
        links.append((label.previous, label.edge))
        if u == target:
            if label.cost > _Wide(Int64.max):
                raise Error("minimum feasible path cost exceeds Int64.max")
            var path = List[Int]()
            var i = here
            while links[i][0] != -1:
                path.append(links[i][1])
                i = links[i][0]
            path.reverse()
            return BudgetedPath(
                True, Int64(label.cost), label.used, path^, len(links), peak
            )

        for pos in range(offsets[u], offsets[u + 1]):
            var id = indices[pos]
            if resource[id] > budget - label.used:
                continue
            var used = label.used + resource[id]
            ref edge = edges[id]
            var v = edge.destination
            if least[v] >= 0 and least[v] <= used:
                continue
            if len(pending) >= Int.max // (2 * size_of[_Candidate]()):
                raise Error("path priority storage exhausted")
            # A repeated vertex would already dominate its revisit, so
            # any extended prefix is simple and the wide total fits.
            pending.push(
                _Candidate(label.cost + _Wide(edge.weight), used, v, here, id)
            )
        peak = max(peak, len(pending))
    return BudgetedPath(False, 0, 0, List[Int](), len(links), peak)
