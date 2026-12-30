"""Capacity-scaled circulation. See docs/blue1/min_cost_circulation.md."""

from std.sys import size_of
from .feasible_circulation import BoundedEdge, feasible_circulation
from ._flow_network import ResidualArc
from .minimum_cost_flow import _CostNetwork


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


def min_cost_circulation(
    n: Int, edges: List[BoundedEdge], costs: List[Int64], demands: List[Int64]
) raises -> MinCostCirculation:
    """Minimize signed unit costs under borrowed capacity bounds and demands.

    Require D42 inputs and one cost per edge. Empty gives zero. Reject
    invalid storage or input and an optimum outside Int64. After D42, make
    O(1+(V+E) log(U+1)) shortest-path searches of O((V+E) log(V+1)) each in
    the worst case for a largest capacity interval U. O(V+E+1) space.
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

    var arcs = List[ResidualArc](capacity=2 * len(edges))
    for i in range(len(edges)):
        ref e = edges[i]
        var f = initial.edge_flows[i]
        arcs.append(ResidualArc(e.source, e.destination, e.upper - f))
        arcs.append(ResidualArc(e.destination, e.source, f - e.lower))
    var solver = _CostNetwork(n, arcs^, costs.copy())
    solver.optimize()
    var prices = solver.shortest_prices()
    var residual = solver^.take_arcs()
    var flow = List[Int64](capacity=len(edges))
    for i in range(len(edges)):
        flow.append(edges[i].lower + residual[2 * i + 1].remaining)

    # Signed products fit 128 bits. The sum of their absolute values
    # fits 256 bits even if the positive terms alone exceed 128 bits.
    var total = _Exact(0)
    for i in range(len(edges)):
        total += _Exact(_Price(flow[i]) * _Price(costs[i]))
    if total < _Exact(Int64.min) or total > _Exact(Int64.max):
        raise Error("minimum circulation cost exceeds Int64 range")
    return MinCostCirculation(True, Int64(total), flow^, prices^, List[Bool]())
