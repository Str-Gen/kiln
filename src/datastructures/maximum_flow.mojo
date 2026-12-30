"""Exact scalar maximum flow and minimum cut; CLRS fourth edition chapter 24.

See docs/maximum-flow.md for the residual-network contract and proofs.
"""

from std.collections import ImmSpan, Span
from std.sys import size_of
from .push_relabel import push_relabel_max_flow


@fieldwise_init
struct CapacityEdge(Copyable, Movable):
    """Directed (source, destination, capacity) record; O(1) copy/move.

    Construction does not validate. max_flow requires dense Int endpoints and
    nonnegative Int64 capacity. Each input position is a distinct edge.
    """

    var source: Int
    var destination: Int
    var capacity: Int64


@fieldwise_init
struct ResidualArc(Copyable, Movable):
    """Owned scalar (source, destination, remaining) snapshot; O(1) copy/move.

    In a result, arcs 2*i and 2*i+1 are the forward and reverse arcs of input
    edge i; reverse index is a ^ 1. Antiparallel originals have separate pairs.
    remaining is nonnegative; each pair sums to its original capacity.
    """

    var source: Int
    var destination: Int
    var remaining: Int64


@fieldwise_init
struct MaxFlowResult(Copyable, Movable):
    """Owned flow/cut certificate; O(V+E+1) storage/copy, O(1) move.

    value is exact maximum flow and cut capacity. edge_flows follows input
    order. source_side marks residual reachability. cut_edge_indices lists
    every original edge from source_side to its complement, in input order,
    including zero-capacity edges. residual_arcs contains paired arc snapshots.
    No references escape. Caller edits may invalidate the certificate; editing
    the input later does not update the result or its original edge indices.
    """

    var value: Int64
    var edge_flows: List[Int64]
    var residual_arcs: List[ResidualArc]
    var source_side: List[Bool]
    var cut_edge_indices: List[Int]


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


comptime _MAX_FLOW_VERTICES = Int.max // (2 * size_of[Int]())
comptime _MAX_FLOW_EDGES = Int.max // (4 * size_of[ResidualArc]())


def _build_residual(
    vertex_count: Int, edges: ImmSpan[CapacityEdge, _], source: Int, sink: Int
) raises -> Tuple[List[ResidualArc], List[Int], List[Int]]:
    """Validate first, then build paired capacities and CSR of arc IDs."""
    if vertex_count < 0 or vertex_count > _MAX_FLOW_VERTICES:
        raise Error("invalid flow vertex count")
    if len(edges) > _MAX_FLOW_EDGES:
        raise Error("flow edge storage is too large")
    if source < 0 or source >= vertex_count:
        raise Error("flow source out of range")
    if sink < 0 or sink >= vertex_count or source == sink:
        raise Error("flow sink must be valid and distinct from source")
    for edge in edges:
        if edge.source < 0 or edge.source >= vertex_count:
            raise Error("capacity edge source out of range")
        if edge.destination < 0 or edge.destination >= vertex_count:
            raise Error("capacity edge destination out of range")
        if edge.capacity < 0:
            raise Error("flow requires nonnegative capacities")

    var arcs = List[ResidualArc](capacity=2 * len(edges))
    var offsets = List[Int](length=vertex_count + 1, fill=0)
    for edge in edges:
        arcs.append(ResidualArc(edge.source, edge.destination, edge.capacity))
        arcs.append(ResidualArc(edge.destination, edge.source, 0))
        offsets[edge.source + 1] += 1
        offsets[edge.destination + 1] += 1
    for v in range(vertex_count):
        offsets[v + 1] += offsets[v]
    # Forward arcs come first in input order. Reverse arcs follow, latest
    # edge first, so returned flow is taken from the latest edges.
    var front = offsets.copy()
    var back = List[Int](capacity=vertex_count)
    for v in range(vertex_count):
        back.append(offsets[v + 1])
    var indices = List[Int](length=len(arcs), fill=0)
    for i in range(len(edges)):
        var u = edges[i].source
        var v = edges[i].destination
        indices[front[u]] = 2 * i
        front[u] += 1
        back[v] -= 1
        indices[back[v]] = 2 * i + 1

    return (arcs^, offsets^, indices^)


def _flow_result(
    edges: ImmSpan[CapacityEdge, _],
    value: Int64,
    var arcs: List[ResidualArc],
    var source_side: List[Bool],
) -> MaxFlowResult:
    """Finish a feasible flow with no residual path to the sink."""
    var flows = List[Int64](capacity=len(edges))
    var cut = List[Int](capacity=len(edges))
    for i in range(len(edges)):
        flows.append(arcs[2 * i + 1].remaining)
        if (
            source_side[edges[i].source]
            and not source_side[edges[i].destination]
        ):
            cut.append(i)
    return MaxFlowResult(value, flows^, arcs^, source_side^, cut^)
