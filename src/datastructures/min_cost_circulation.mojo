"""Integral negative-cycle cancellation. See docs/blue1/min_cost_circulation.md."""

from std.sys import size_of
from .feasible_circulation import BoundedEdge, feasible_circulation


comptime _Price = SIMD[DType.int128, 1]
comptime _Exact = SIMD[DType.int256, 1]


@fieldwise_init
struct MinCostCirculation(Copyable, Movable):
    """Owned optimum and residual prices, or a D42 violating set.

    On success the violating set is empty. On infeasibility cost is
    zero and flows and prices are empty. O(V+E+1) copy and storage.
    """

    var feasible: Bool
    var total_cost: Int64
    var edge_flows: List[Int64]
    var potentials: List[_Price]
    var violating_set: List[Bool]


def _relax(
    edges: List[BoundedEdge],
    costs: List[Int64],
    flow: List[Int64],
    mut distance: List[_Exact],
    mut parent: List[Int],
) -> Int:
    # A virtual source reaches every vertex at cost zero, even inside
    # a disconnected component. Encode the reversed arc with an odd ID.
    var n = len(distance)
    for v in range(n):
        distance[v] = 0
        parent[v] = -1
    var last = -1
    for _ in range(n):
        last = -1
        for i in range(len(edges)):
            ref e = edges[i]
            var u = e.source
            var v = e.destination
            var cost = _Exact(costs[i])
            if flow[i] < e.upper and distance[u] + cost < distance[v]:
                distance[v] = distance[u] + cost
                parent[v] = 2 * i
                last = v
            if flow[i] > e.lower and distance[v] - cost < distance[u]:
                distance[u] = distance[v] - cost
                parent[u] = 2 * i + 1
                last = u
        if last == -1:
            break
    return last


def _previous(edges: List[BoundedEdge], a: Int) raises -> Int:
    if a < 0:
        raise Error("missing residual predecessor")
    return edges[a // 2].source if a % 2 == 0 else edges[a // 2].destination


def _cancel(
    edges: List[BoundedEdge],
    mut flow: List[Int64],
    parent: List[Int],
    last: Int,
) raises:
    # A change in the Vth pass leads backward into a negative cycle.
    var v = last
    for _ in range(len(parent)):
        v = _previous(edges, parent[v])
    var start = v
    var amount = Int64.max
    while True:
        var a = parent[v]
        v = _previous(edges, a)
        var i = a // 2
        amount = min(
            amount,
            edges[i].upper - flow[i] if a % 2
            == 0 else flow[i] - edges[i].lower,
        )
        if v == start:
            break
    while True:
        var a = parent[v]
        v = _previous(edges, a)
        if a % 2 == 0:
            flow[a // 2] += amount
        else:
            flow[a // 2] -= amount
        if v == start:
            break


def min_cost_circulation(
    n: Int, edges: List[BoundedEdge], costs: List[Int64], demands: List[Int64]
) raises -> MinCostCirculation:
    """Minimize signed unit costs under borrowed capacity bounds and demands.

    Require D42 inputs and one cost per edge. Empty gives zero. Reject
    invalid storage or input and an optimum outside Int64. After D42,
    O((K+1)*(V+1)*(E+1)) time for K integral cycle improvements,
    O(V+E+1) space. K can be pseudopolynomial in numerical values.
    """
    if n < 0 or n > Int.max // size_of[_Exact]() or len(costs) != len(edges):
        raise Error("invalid cost list or price storage")
    var initial = feasible_circulation(n, edges, demands)
    if not initial.feasible:
        var violation = List[Bool]()
        swap(violation, initial.violating_set)
        return MinCostCirculation(
            False, 0, List[Int64](), List[_Price](), violation^
        )

    var flow = List[Int64]()
    swap(flow, initial.edge_flows)
    var distance = List[_Exact](length=n, fill=0)
    var parent = List[Int](length=n, fill=-1)
    while True:
        var last = _relax(edges, costs, flow, distance, parent)
        if last < 0:
            break
        _cancel(edges, flow, parent, last)

    # Signed products fit 128 bits. The sum of their absolute values
    # fits 256 bits even if the positive terms alone exceed 128 bits.
    var total = _Exact(0)
    for i in range(len(edges)):
        total += _Exact(_Price(flow[i]) * _Price(costs[i]))
    if total < _Exact(Int64.min) or total > _Exact(Int64.max):
        raise Error("minimum circulation cost exceeds Int64 range")
    var prices = List[_Price](capacity=n)
    for d in distance:
        # Without a negative cycle a shortest path has < V edges.
        prices.append(_Price(d))
    return MinCostCirculation(True, Int64(total), flow^, prices^, List[Bool]())
