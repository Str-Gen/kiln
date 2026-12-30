"""Lower-bound reduction. See docs/blue1/feasible_circulation.md."""

from ._flow_network import CapacityEdge, _MAX_FLOW_VERTICES, _MAX_FLOW_EDGES
from .push_relabel import _push_relabel


@fieldwise_init
struct BoundedEdge(Copyable, Movable):
    """Directed edge. Solvers check endpoints and 0 <= lower <= upper."""

    var source: Int
    var destination: Int
    var lower: Int64
    var upper: Int64


@fieldwise_init
struct CirculationResult(Copyable, Movable):
    """Own feasible flows in input order or a violating vertex subset.

    The unused List is empty. On failure, summed demand in the subset
    is outside the range possible across its boundary. O(V+E+1) copy.
    """

    var feasible: Bool
    var edge_flows: List[Int64]
    var violating_set: List[Bool]


comptime _Balance = SIMD[DType.int128, 1]


def feasible_circulation(
    n: Int, edges: List[BoundedEdge], demands: List[Int64]
) raises -> CirculationResult:
    """Borrow bounded edges and required net inflow per vertex.

    Validate all endpoints, bounds, sizes and demand length. Infeasibility
    returns a certificate. Empty with empty Lists is feasible. A transformed
    graph exceeding storage limits raises. With E' = V+E+1, worst-case time
    is O((V+2)*E' + (V+2)^2*sqrt(E')) and space O(E'). No references escape.
    """
    if n < 0 or n > _MAX_FLOW_VERTICES - 2 or len(demands) != n:
        raise Error("invalid circulation vertex count or demands")
    if len(edges) > _MAX_FLOW_EDGES:
        raise Error("too many bounded edges")
    for e in edges:
        if (
            e.source < 0
            or e.source >= n
            or e.destination < 0
            or e.destination >= n
        ):
            raise Error("bounded edge endpoint outside graph")
        if e.lower < 0 or e.upper < e.lower:
            raise Error("invalid capacity interval")
    var total = _Balance(0)
    for d in demands:
        total += _Balance(d)
    if total != 0:
        return CirculationResult(
            False, List[Int64](), List[Bool](length=n, fill=True)
        )

    var need = List[_Balance](length=n, fill=0)
    for v in range(n):
        need[v] = _Balance(demands[v])
    for e in edges:
        need[e.source] += _Balance(e.lower)
        need[e.destination] -= _Balance(e.lower)

    # Split large imbalances across parallel auxiliary arcs. Check the
    # exact count before narrowing. Int64.min is negated only in 128 bits.
    var limit = _Balance(Int64.max)
    var count = _Balance(len(edges))
    var required = _Balance(0)
    for b in need:
        if b > 0:
            required += b
        if b != 0:
            var mag = b if b > 0 else -b
            count += 1 + (mag - 1) // limit
    if count > _Balance(_MAX_FLOW_EDGES):
        raise Error("circulation reduction exceeds edge storage")

    var network = List[CapacityEdge](capacity=Int(count))
    for e in edges:
        network.append(CapacityEdge(e.source, e.destination, e.upper - e.lower))
    for v in range(n):
        var b = need[v]
        var amount = b if b > 0 else -b
        while amount > 0:
            var piece = min(amount, limit)
            if b > 0:
                network.append(CapacityEdge(v, n + 1, Int64(piece)))
            else:
                network.append(CapacityEdge(n, v, Int64(piece)))
            amount -= piece

    var value, arcs, side = _push_relabel(n + 2, Span(network), n, n + 1)
    if value != required:
        # Project the residual source side back to original vertices.
        _ = side.pop()
        _ = side.pop()
        return CirculationResult(False, List[Int64](), side^)
    var flow = List[Int64](capacity=len(edges))
    for i in range(len(edges)):
        flow.append(edges[i].lower + arcs[2 * i + 1].remaining)
    return CirculationResult(True, flow^, List[Bool]())
