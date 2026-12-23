"""Scalar FIFO discharge. See docs/blue1/push_relabel.md."""

from std.collections import Deque, ImmSpan
from .maximum_flow import (
    CapacityEdge,
    ResidualArc,
    MaxFlowResult,
    _build_residual,
    _flow_result,
)


comptime _Excess = SIMD[DType.int128, 1]


def push_relabel_max_flow[
    use_gap: Bool = False
](
    n: Int, edges: List[CapacityEdge], source: Int, sink: Int
) raises -> MaxFlowResult:
    """Borrow a List with the same contract as the span overload."""
    return push_relabel_max_flow[use_gap](n, Span(edges), source, sink)


def push_relabel_max_flow[
    use_gap: Bool = False
](
    n: Int, edges: ImmSpan[CapacityEdge, _], source: Int, sink: Int
) raises -> MaxFlowResult:
    """Own a feasible maximum flow and a minimum cut for borrowed edges.

    Require distinct valid dense terminals, valid endpoints and nonnegative
    Int64 capacities. Empty edges give zero. Loops carry zero. Invalid
    input, storage bounds or a maximum above Int64.max raise. Flow and
    residual pairs retain original edge positions. O(V+E+V*V*E+1)
    worst-case time and O(V+E+1) space. Set use_gap=True to raise
    regions separated from the sink by a missing height. The choice
    may affect individual edge flows, preserving optimality and cut.
    """
    var value, arcs, side = _push_relabel[use_gap](n, edges, source, sink)
    if value > _Excess(Int64.max):
        raise Error("maximum flow exceeds Int64.max")
    return _flow_result(edges, Int64(value), arcs^, side^)


def _push_relabel[
    use_gap: Bool = False
](
    n: Int, edges: ImmSpan[CapacityEdge, _], source: Int, sink: Int
) raises -> Tuple[_Excess, List[ResidualArc], List[Bool]]:
    # Keep aggregate flow wide for circulation reductions as well.
    var arcs, offsets, indices = _build_residual(n, edges, source, sink)
    var excess = List[_Excess](length=n, fill=0)
    var active = Deque[Int](capacity=n, shrink=False)
    for pos in range(offsets[source], offsets[source + 1]):
        var a = indices[pos]
        var v = arcs[a].destination
        var amount = arcs[a].remaining
        if not amount or v == source:
            continue
        if v != sink and excess[v] == 0:
            active.append(v)
        excess[v] += _Excess(amount)
        excess[source] -= _Excess(amount)
        arcs[a].remaining = 0
        arcs[a ^ 1].remaining += amount

    # Start with exact residual distance to sink. After saturation the
    # source has no nonloop exit. Other unreachable vertices start one
    # level above source so they can immediately return a direct excess.
    var height = List[Int](length=n, fill=n + 1)
    height[source] = n
    height[sink] = 0
    var reached = List[Int](capacity=n)
    reached.append(sink)
    var head = 0
    while head < len(reached):
        var u = reached[head]
        head += 1
        for pos in range(offsets[u], offsets[u + 1]):
            var a = indices[pos]
            var v = arcs[a].destination
            if arcs[a ^ 1].remaining and height[v] == n + 1:
                height[v] = height[u] + 1
                reached.append(v)

    var population = List[Int]()
    comptime if use_gap:
        population = List[Int](length=n, fill=0)
        for h in height:
            if h < n:
                population[h] += 1

    var current = offsets.copy()
    while len(active):
        var u = active.popleft()
        while excess[u] > 0:
            if current[u] == offsets[u + 1]:
                comptime if use_gap:
                    var h = height[u]
                    if h < n:
                        if population[h] == 1:
                            # Only u could leave this band for level h-1.
                            # Its exhausted cursor rules that out.
                            for w in range(n):
                                if h <= height[w] < n:
                                    population[height[w]] -= 1
                                    height[w] = n + 1
                                    current[w] = offsets[w]
                            continue
                        population[h] -= 1
                # Positive excess implies a nonloop residual path back
                # to source. Its first arc bounds the new height.
                var lowest = 2 * n
                for pos in range(offsets[u], offsets[u + 1]):
                    var a = indices[pos]
                    var v = arcs[a].destination
                    if arcs[a].remaining and v != u:
                        lowest = min(lowest, height[v])
                height[u] = lowest + 1
                comptime if use_gap:
                    if height[u] < n:
                        population[height[u]] += 1
                current[u] = offsets[u]
                continue
            var a = indices[current[u]]
            var v = arcs[a].destination
            if not arcs[a].remaining or height[u] != height[v] + 1:
                current[u] += 1
                continue
            var amount = min(excess[u], _Excess(arcs[a].remaining))
            if v != source and v != sink and excess[v] == 0:
                active.append(v)
            excess[u] -= amount
            excess[v] += amount
            arcs[a].remaining -= Int64(amount)
            arcs[a ^ 1].remaining += Int64(amount)

    # Reachability gives a cut even when the flow contains a circulation.
    var side = List[Bool](length=n, fill=False)
    side[source] = True
    reached.clear()
    reached.append(source)
    head = 0
    while head < len(reached):
        var u = reached[head]
        head += 1
        for pos in range(offsets[u], offsets[u + 1]):
            var a = indices[pos]
            var v = arcs[a].destination
            if arcs[a].remaining and not side[v]:
                side[v] = True
                reached.append(v)
    return (excess[sink], arcs^, side^)
