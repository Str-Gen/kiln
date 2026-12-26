"""Exact extremal cycle means via Karp's walk-length characterization."""

from std.collections import ImmSpan
from .weighted_graph_algorithms import WeightedEdge, _check_weighted_input


@fieldwise_init
struct MeanCycle(Copyable, Movable):
    """Owned input edge indices in circular order and their exact sum.

    The nonempty cycle visits each source once. Its exact mean is
    total_weight / len(edge_indices). Deep copy takes O(cycle length).
    Editing either the inputs or fields can invalidate the certificate.
    """

    var edge_indices: List[Int]
    var total_weight: Int128

    def mean(self) -> Float64:
        """Approximate the exact ratio in O(1), with binary64 rounding."""
        return Float64(self.total_weight) / Float64(len(self.edge_indices))


@fieldwise_init
struct _Ratio(ImplicitlyCopyable):
    var weight: Int128
    var steps: Int128

    def _below(self, other: Self) -> Bool:
        return self.weight * other.steps < other.weight * self.steps


def _advance[
    maximum: Bool, track: Bool
](
    edges: ImmSpan[WeightedEdge, _],
    mut dist: List[Int128],
    mut work: List[Int128],
    mut last: List[Int],
) -> Bool:
    for i in range(len(work)):
        work[i] = Int128.max
    var found = False
    for i in range(len(edges)):
        ref e = edges[i]
        var old = dist[e.source]
        if old == Int128.max:
            continue
        var cost = Int128(e.weight)
        comptime if maximum:
            cost = -cost
        var cand = old + cost
        if cand < work[e.destination]:
            found = True
            work[e.destination] = cand
            comptime if track:
                last[e.destination] = i
    swap(dist, work)
    return found


def _steady(dist: List[Int128], previous: List[Int128]) -> Int:
    # If successive finite rows differ by one constant, previous
    # is already a feasible potential for that mean. All incoming
    # predecessor edges attain equality on this stable vertex set.
    var first = -1
    var offset = Int128(0)
    for i in range(len(dist)):
        if dist[i] == Int128.max:
            if previous[i] != Int128.max:
                return -1
        elif first < 0:
            first = i
            offset = dist[i] - previous[i]
        elif dist[i] - previous[i] != offset:
            return -1
    return first


def _slope[
    maximum: Bool
](
    n: Int,
    edges: ImmSpan[WeightedEdge, _],
    limit: Int,
    final: List[Int128],
    mut work: List[Int128],
) -> Tuple[Int, _Ratio]:
    var unused = List[Int]()
    var previous = List[Int128](length=n, fill=0)
    var worst = List[_Ratio](length=n, fill=_Ratio(0, 1))
    # Replay the rows instead of retaining a quadratic distance table.
    for k in range(limit):
        if k:
            _ = _advance[maximum, False](edges, previous, work, unused)
        for v in range(n):
            if final[v] != Int128.max and previous[v] != Int128.max:
                var candidate = _Ratio(
                    final[v] - previous[v], Int128(limit - k)
                )
                if not k or worst[v]._below(candidate):
                    worst[v] = candidate
    var best = -1
    for v in range(n):
        if final[v] != Int128.max and (
            best < 0 or worst[v]._below(worst[best])
        ):
            best = v
    return (best, worst[best])


def _certificate[
    maximum: Bool
](
    n: Int,
    edges: ImmSpan[WeightedEdge, _],
    limit: Int,
    v: Int,
    ratio: _Ratio,
) raises -> MeanCycle:
    # Shifting each weight by the optimum leaves no negative cycle.
    # Record the last incoming edge of a LONGEST cheapest walk (up
    # to the limit) at each vertex. A tie must favor a later length.
    var dist = List[Int128](length=n, fill=0)
    var work = List[Int128](length=n, fill=0)
    var potential = List[Int128](length=n, fill=0)
    var last = List[Int](length=n, fill=-1)
    var pred = List[Int](length=n, fill=-1)
    for k in range(1, limit + 1):
        _ = _advance[maximum, True](edges, dist, work, last)
        var shift = Int128(k) * ratio.weight
        for u in range(n):
            if dist[u] != Int128.max:
                var value = dist[u] * ratio.steps - shift
                if value <= potential[u]:
                    potential[u] = value
                    pred[u] = last[u]
    return _extract(edges, pred, v)


def _extract(
    edges: ImmSpan[WeightedEdge, _], pred: List[Int], var v: Int
) raises -> MeanCycle:
    var n = len(pred)
    # Walk back from a minimizer. Each tight edge loses at most one
    # unit of available length, so a vertex repeats before a dead end.
    var seen = List[Int](length=n, fill=-1)
    var length = 0
    while seen[v] < 0:
        if pred[v] < 0:
            raise Error("missing tight predecessor in mean cycle")
        seen[v] = length
        length += 1
        v = edges[pred[v]].source
    var count = length - seen[v]
    var ids = List[Int](capacity=count)
    var total = Int128(0)
    for _ in range(count):
        var id = pred[v]
        ids.append(id)
        total += Int128(edges[id].weight)
        v = edges[id].source
    ids.reverse()
    return MeanCycle(ids^, total)


def _trial[
    maximum: Bool
](
    edges: ImmSpan[WeightedEdge, _],
    pred: List[Int],
    mut potential: List[Int128],
) -> Int:
    # Try a cycle from the first incoming choices. Even when shortest
    # walk rows are periodic, vertex potentials can certify optimality.
    # The scratch row starts at zero and is overwritten on the next step.
    var v = edges[0].destination
    while potential[v] == 0:
        if pred[v] < 0:
            return -1
        potential[v] = 1
        v = edges[pred[v]].source
    var root = v
    var total = Int128(0)
    var length = Int128(0)
    while True:
        ref e = edges[pred[v]]
        total += Int128(e.weight)
        length += 1
        v = e.source
        if v == root:
            break

    # Make the candidate edges tight, keeping the other potentials
    # at their existing values. A successful test against ALL arcs is
    # a proof because the potential differences telescope on any cycle.
    while True:
        ref e = edges[pred[v]]
        potential[e.source] = potential[v] + total - length * Int128(e.weight)
        v = e.source
        if v == root:
            break
    for e in edges:
        var reduced = (
            length * Int128(e.weight)
            - total
            + potential[e.source]
            - potential[e.destination]
        )
        comptime if maximum:
            if reduced > 0:
                return -1
        else:
            if reduced < 0:
                return -1
    return root


def _mean_cycle[
    maximum: Bool
](vertex_count: Int, edges: ImmSpan[WeightedEdge, _]) raises -> Optional[
    MeanCycle
]:
    # Products of two lengths and a difference of signed 64-bit costs
    # fit signed 128-bit arithmetic, including negation of Int64.min.
    if vertex_count > 2147483647:
        raise Error("mean cycle vertex count exceeds arithmetic bound")
    _check_weighted_input(vertex_count, edges)
    if not len(edges):
        return None
    var limit = min(vertex_count, len(edges) + 1)
    # All vertices start at zero. Each step computes the minimum
    # cost of exactly one additional arc from any starting vertex.
    var dist = List[Int128](length=vertex_count, fill=0)
    var work = List[Int128](length=vertex_count, fill=0)
    var last = List[Int](length=vertex_count, fill=-1)
    for step in range(limit):
        if not _advance[maximum, True](edges, dist, work, last):
            return None
        var root = _steady(dist, work)
        if root < 0 and step == 0:
            root = _trial[maximum](edges, last, work)
        if root >= 0:
            return _extract(edges, last, root)
    var (vertex, ratio) = _slope[maximum](
        vertex_count, edges, limit, dist, work
    )
    return _certificate[maximum](vertex_count, edges, limit, vertex, ratio)


def minimum_mean_cycle(
    vertex_count: Int, edges: ImmSpan[WeightedEdge, _]
) raises -> Optional[MeanCycle]:
    """Minimize mean Int64 cost per edge of a directed cycle.

    Borrow edges unchanged. Accept loops and parallel arcs. Require
    0 <= V <= 2^31-1, endpoints in [0,V) and representable input
    buffers. Return None for a DAG, including empty. Ties give one
    deterministic witness. O(1+V+V*E) time and O(1+V) extra space.
    """
    return _mean_cycle[False](vertex_count, edges)


def maximum_mean_cycle(
    vertex_count: Int, edges: ImmSpan[WeightedEdge, _]
) raises -> Optional[MeanCycle]:
    """Maximize mean Int64 cost with the same contract as minimum_mean_cycle.

    Borrow inputs, return an independent certificate or None for a DAG.
    O(1+V+V*E) time and O(1+V) extra space. Negation widens first.
    """
    return _mean_cycle[True](vertex_count, edges)
