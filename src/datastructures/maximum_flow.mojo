"""Exact scalar maximum flow and minimum cut; CLRS fourth edition chapter 24.

See docs/maximum-flow.md for the residual-network contract and proofs.
"""

from std.collections import ImmSpan, Span
from ._flow_network import (
    CapacityEdge,
    MaxFlowResult,
    ResidualArc,
    _build_residual,
    _flow_result,
)
from .push_relabel import push_relabel_max_flow


def max_flow(
    vertex_count: Int, edges: List[CapacityEdge], source: Int, sink: Int
) raises -> MaxFlowResult:
    """Borrow a List with the same contract as the span overload."""
    return max_flow(vertex_count, Span(edges), source, sink)


def max_flow(
    vertex_count: Int, edges: ImmSpan[CapacityEdge, _], source: Int, sink: Int
) raises -> MaxFlowResult:
    """Borrow edges and return a maximum-flow/minimum-cut snapshot.

    Validate all endpoints/capacities and storage bounds before allocation.
    Invalid/equal terminals raise, including all terminals when V=0. Empty
    edge lists with valid distinct terminals return zero. Loops, parallel and
    antiparallel edges are accepted; loop flow is zero. Start from zero on each
    call; no warm start or mutation of input. Raise without a partial result
    exactly when the maximum value exceeds Int64.max. Allocation failure uses
    stdlib behavior. Forward to push_relabel_max_flow with its worst-case
    O(1+V+VE+V^2 sqrt(E)) time and O(V+E+1) total space. Equal optima are
    deterministic but not promised to match other solvers' edge flows. The
    source side is always the smallest one among minimum cuts.
    """
    return push_relabel_max_flow(vertex_count, edges, source, sink)


def edmonds_karp(
    vertex_count: Int, edges: List[CapacityEdge], source: Int, sink: Int
) raises -> MaxFlowResult:
    """Borrow a List with the same contract as the span overload."""
    return edmonds_karp(vertex_count, Span(edges), source, sink)


def edmonds_karp(
    vertex_count: Int, edges: ImmSpan[CapacityEdge, _], source: Int, sink: Int
) raises -> MaxFlowResult:
    """Solve by shortest augmenting paths; CLRS fourth edition §24.2.

    Same input, error and result contract as max_flow, which has the better
    bound. Worst-case O(V+E+VE^2+1) time, O(V+E+1) space. BFS
    examines a row's forward arcs in input order, then its reverse arcs from
    latest to earliest edge.
    """
    var arcs, offsets, indices = _build_residual(
        vertex_count, edges, source, sink
    )
    var parent = List[Int](length=vertex_count, fill=-1)
    var queue = List[Int](length=vertex_count, fill=0)
    var count = 0
    var value = Int64(0)
    while True:
        # Reset only reached vertices: isolated vertices must not add O(V)
        # work to every augmentation.
        for i in range(count):
            parent[queue[i]] = -1
        parent[source] = -2
        queue[0] = source
        count = 1
        var head = 0
        while head < count:
            var u = queue[head]
            head += 1
            for position in range(offsets[u], offsets[u + 1]):
                var a = indices[position]
                var v = arcs[a].destination
                if arcs[a].remaining > 0 and parent[v] == -1:
                    parent[v] = a
                    queue[count] = v
                    count += 1
        if parent[sink] == -1:
            break
        var amount = Int64.max
        var v = sink
        while v != source:
            var a = parent[v]
            amount = min(amount, arcs[a].remaining)
            v = arcs[a].source
        if value > Int64.max - amount:
            raise Error("maximum flow exceeds Int64.max")
        value += amount
        v = sink
        while v != source:
            var a = parent[v]
            arcs[a].remaining -= amount
            arcs[a ^ 1].remaining += amount
            v = arcs[a].source

    var source_side = List[Bool](length=vertex_count, fill=False)
    for i in range(count):
        source_side[queue[i]] = True
    return _flow_result(edges, value, arcs^, source_side^)
