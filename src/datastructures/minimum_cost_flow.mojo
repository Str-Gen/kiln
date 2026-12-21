"""Successive shortest paths with potentials; see docs/minimum-cost-flow.md."""

from std.collections import ImmSpan, Span
from std.sys import size_of
from .maximum_flow import ResidualArc
from .indexed_priority_queue import IndexedPriorityQueue, PriorityEntry


@fieldwise_init
struct CostEdge(Copyable, Movable):
    """Directed (source, destination, capacity, cost); O(1) copy/move.

    Construction is unchecked. Solver requires dense endpoints and nonnegative
    Int64 capacity and per-unit cost, including on unused edges and loops.
    Each input position identifies a separate edge.
    """

    var source: Int
    var destination: Int
    var capacity: Int64
    var cost: Int64


@fieldwise_init
struct MinCostFlowResult(Copyable, Movable):
    """Owned optimum snapshot; O(E+1) storage/copy, O(1) move.

    value is the maximum flow up to the requested limit; total_cost is the
    minimum cost at that value. edge_flows follows input order. residual_arcs
    uses the same forward/reverse pairing as MaxFlowResult (2*i, 2*i+1).
    Reverse costs are implicit negations of original costs. No references
    escape; editing input does not update this snapshot. Caller edits may
    invalidate its invariants. Equal optima need not match other solvers.
    """

    var value: Int64
    var total_cost: Int64
    var edge_flows: List[Int64]
    var residual_arcs: List[ResidualArc]


def min_cost_flow(
    vertex_count: Int,
    edges: List[CostEdge],
    source: Int,
    sink: Int,
    *,
    flow_limit: Optional[Int64] = None,
) raises -> MinCostFlowResult:
    """Borrow a List with the same contract as the span overload."""
    return min_cost_flow(
        vertex_count, Span(edges), source, sink, flow_limit=flow_limit
    )


def min_cost_flow(
    vertex_count: Int,
    edges: ImmSpan[CostEdge, _],
    source: Int,
    sink: Int,
    *,
    flow_limit: Optional[Int64] = None,
) raises -> MinCostFlowResult:
    """Borrow edges and solve minimum-cost maximum flow from zero.

    None means unlimited; a nonnegative limit maximizes value up to that limit,
    without requiring feasibility of the full limit. Empty edges return zero
    for valid distinct terminals. Loops have zero flow; parallel/antiparallel
    edges are independent. Validate all inputs even for limit zero. Invalid
    inputs or unrepresentable optimum value/cost raise without partial output
    or input mutation. Int128 distances allow paths outside Int64; only result
    arithmetic is restricted to Int64. Allocation failure uses stdlib behavior.
    Deterministic ties use vertex ID and input arc order. No warm start.
    O(V+E+(A+1)(V+E)log(V+1)) time, O(V+E+1) total space, where A is the number
    of augmentations (at most the integral returned flow for successful calls).
    """
    comptime Wide = SIMD[DType.int128, 1]
    if vertex_count < 0 or vertex_count > Int.max // (
        2 * size_of[PriorityEntry[Wide]]()
    ):
        raise Error("invalid cost-flow vertex count")
    if len(edges) > Int.max // (4 * size_of[ResidualArc]()):
        raise Error("cost-flow edge storage is too large")
    if source < 0 or source >= vertex_count:
        raise Error("cost-flow source out of range")
    if sink < 0 or sink >= vertex_count or source == sink:
        raise Error("cost-flow sink must be valid and distinct")
    if flow_limit and flow_limit.value() < 0:
        raise Error("flow limit must be nonnegative")
    for edge in edges:
        if edge.source < 0 or edge.source >= vertex_count:
            raise Error("cost edge source out of range")
        if edge.destination < 0 or edge.destination >= vertex_count:
            raise Error("cost edge destination out of range")
        if edge.capacity < 0 or edge.cost < 0:
            raise Error(
                "minimum-cost flow requires nonnegative capacity and cost"
            )

    var arcs = List[ResidualArc](capacity=2 * len(edges))
    var offsets = List[Int](length=vertex_count + 1, fill=0)
    for edge in edges:
        arcs.append(ResidualArc(edge.source, edge.destination, edge.capacity))
        arcs.append(ResidualArc(edge.destination, edge.source, 0))
        offsets[edge.source + 1] += 1
        offsets[edge.destination + 1] += 1
    for v in range(vertex_count):
        offsets[v + 1] += offsets[v]
    var cursor = offsets.copy()
    var indices = List[Int](length=len(arcs), fill=0)
    for a in range(len(arcs)):
        var u = arcs[a].source
        indices[cursor[u]] = a
        cursor[u] += 1

    var potentials = List[Wide](length=vertex_count, fill=0)
    var distances = List[Wide](length=vertex_count, fill=Wide.max)
    var parent = List[Int](length=vertex_count, fill=-1)
    var settled = List[Bool](length=vertex_count, fill=False)
    var queue = IndexedPriorityQueue[Wide](vertex_count)
    var value = Int64(0)
    var total_cost = Int64(0)
    while True:
        if flow_limit and value == flow_limit.value():
            break
        for v in range(vertex_count):
            distances[v] = Wide.max
            parent[v] = -1
            settled[v] = False
        distances[source] = 0
        queue.insert(source, Wide(0))
        while len(queue):
            var u = queue.pop_min().id
            settled[u] = True
            for position in range(offsets[u], offsets[u + 1]):
                var a = indices[position]
                var v = arcs[a].destination
                if arcs[a].remaining == 0 or settled[v]:
                    continue
                var cost = Wide(edges[a // 2].cost)
                if a % 2:
                    cost = -cost
                var candidate = (
                    distances[u] + cost + potentials[u] - potentials[v]
                )
                if candidate < distances[v]:
                    distances[v] = candidate
                    parent[v] = a
                    if queue.contains(v):
                        queue.change_priority(v, candidate)
                    else:
                        queue.insert(v, candidate)
        if parent[sink] == -1:
            break
        # Never add the infinity sentinel. Residual reachability can only shrink.
        for v in range(vertex_count):
            if settled[v]:
                potentials[v] += distances[v]
        var amount = Int64.max
        if flow_limit:
            amount = flow_limit.value() - value
        var v = sink
        while v != source:
            var a = parent[v]
            amount = min(amount, arcs[a].remaining)
            v = arcs[a].source
        if value > Int64.max - amount:
            raise Error("minimum-cost flow value exceeds Int64.max")
        # Marginal path costs are nonnegative. Divide before multiplying: even
        # a Wide path cost times Int64 capacity need not fit in Int128.
        var path_cost = potentials[sink]
        if path_cost > Wide(Int64.max - total_cost) // Wide(amount):
            raise Error("minimum-cost flow total cost exceeds Int64.max")
        total_cost += Int64(path_cost * Wide(amount))
        value += amount
        v = sink
        while v != source:
            var a = parent[v]
            arcs[a].remaining -= amount
            arcs[a ^ 1].remaining += amount
            v = arcs[a].source

    var flows = List[Int64](capacity=len(edges))
    for i in range(len(edges)):
        flows.append(arcs[2 * i + 1].remaining)
    return MinCostFlowResult(value, total_cost, flows^, arcs^)
