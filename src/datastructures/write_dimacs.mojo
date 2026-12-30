"""Canonical DIMACS maximum-flow output. See docs/blue1/write_dimacs.md."""

from .read_dimacs import DimacsFlow
from ._flow_network import _MAX_FLOW_VERTICES, _MAX_FLOW_EDGES


def write_dimacs(flow: DimacsFlow) raises -> String:
    """Return canonical one-based max-flow records with LF terminators.

    Borrow the instance and validate bounds, distinct terminals, arc
    endpoints and nonnegative capacities. Include zero-capacity edges
    and parallel edges in input order. Allow zero arcs. O(1+output
    bytes) time and storage. No borrowed data escapes.
    """
    var n = flow.vertex_count
    var m = len(flow.edges)
    if n < 2 or n > _MAX_FLOW_VERTICES or m > _MAX_FLOW_EDGES:
        raise Error("invalid DIMACS dimensions")
    if (
        flow.source < 0
        or flow.source >= n
        or flow.sink < 0
        or flow.sink >= n
        or flow.source == flow.sink
    ):
        raise Error("invalid DIMACS terminals")
    for e in flow.edges:
        if (
            e.source < 0
            or e.source >= n
            or e.destination < 0
            or e.destination >= n
            or e.capacity < 0
        ):
            raise Error("invalid DIMACS arc")
    var result = String()
    result.write("p max ", n, " ", m, "\n")
    result.write("n ", flow.source + 1, " s\n")
    result.write("n ", flow.sink + 1, " t\n")
    for e in flow.edges:
        result.write(
            "a ", e.source + 1, " ", e.destination + 1, " ", e.capacity, "\n"
        )
    return result^
