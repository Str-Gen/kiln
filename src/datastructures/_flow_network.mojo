"""Records and residual network shared by the flow solvers.

See docs/maximum-flow.md for the residual-network contract and proofs.
"""

from std.collections import ImmSpan
from std.sys import size_of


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
