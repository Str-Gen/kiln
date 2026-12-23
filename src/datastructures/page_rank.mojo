"""Uniform PageRank with explicit sink mass. See docs/blue1/page_rank.md."""
from std.math import isfinite
from .graph import DirectedGraph, _MAX_VERTICES, _MAX_EDGES
from .weighted_histogram import _Sum


@fieldwise_init
struct PageRankResult(Copyable, Movable):
    """Owned probabilities, last L1 step and final mass on sinks.

    Convergence tests the last step. Empty is converged. With zero
    steps on a nonempty graph delta is zero and converged is false.
    Independent copies cost O(V+1) time and space.
    """

    var ranks: List[Float64]
    var iterations: Int
    var delta: Float64
    var dangling_mass: Float64
    var converged: Bool


def page_rank[
    G: DirectedGraph
](
    graph: G,
    *,
    max_iterations: Int = 20,
    damping: Float64 = 0.85,
    tolerance: Float64 = 1.0e-12,
    early_stop: Bool = False,
) raises -> PageRankResult:
    """Borrow a stable dense directed graph. Start and teleport uniformly.

    Redistribute dangling mass uniformly. Count parallel arcs separately.
    Validate graph even at zero iterations. Require a nonnegative limit,
    finite damping in [0,1] and finite nonnegative absolute L1 tolerance.
    Stop early only on request. Reject numerical breakdown. Empty takes
    zero steps. O(1+(1+steps)(V+E)) worst-case time with O(1+V) storage.
    """
    if (
        max_iterations < 0
        or not isfinite(damping)
        or damping < 0
        or damping > 1
    ):
        raise Error("invalid PageRank iteration limit or damping")
    if not isfinite(tolerance) or tolerance < 0:
        raise Error("invalid PageRank tolerance")
    var n = graph.vertex_count()
    if n < 0 or n > _MAX_VERTICES:
        raise Error("invalid PageRank vertex count")
    if n == 0:
        return PageRankResult(List[Float64](), 0, 0, 0, True)
    var edges = 0
    var sink_count = 0
    var degrees = List[Int](capacity=n)
    for u in range(n):
        var degree = graph.out_degree(u)
        if degree < 0 or degree > _MAX_EDGES - edges:
            raise Error("invalid PageRank edge count")
        for i in range(degree):
            var v = graph.neighbor_at(u, i)
            if v < 0 or v >= n:
                raise Error("invalid PageRank endpoint")
        sink_count += Int(degree == 0)
        edges += degree
        degrees.append(degree)
    var size = Float64(n)
    var ranks = List[Float64](length=n, fill=1.0 / size)
    var sinks = Float64(sink_count) / size
    var change = Float64(0)
    var converged = False
    var iterations = 0
    var incoming = List[_Sum](length=n, fill=_Sum(0, 0))
    while iterations < max_iterations:
        var base = ((1 - damping) + damping * sinks) / size
        for v in range(n):
            incoming[v] = _Sum(base, 0)
        for u in range(n):
            if degrees[u]:
                var share = (damping * ranks[u]) / Float64(degrees[u])
                for i in range(degrees[u]):
                    var v = graph.neighbor_at(u, i)
                    incoming[v] = incoming[v].plus(share)
        # Finish every contribution before overwriting any old rank.
        var total = _Sum(0, 0)
        for x in incoming:
            total = total.plus(x.main + x.correction)
        var mass = total.main + total.correction
        if mass <= 0 or not isfinite(mass):
            raise Error("invalid PageRank total mass")
        var delta = _Sum(0, 0)
        var dangling = _Sum(0, 0)
        for v in range(n):
            var updated = (incoming[v].main + incoming[v].correction) / mass
            if updated < 0 or not isfinite(updated):
                raise Error("invalid PageRank probability")
            delta = delta.plus(abs(updated - ranks[v]))
            if not degrees[v]:
                dangling = dangling.plus(updated)
            ranks[v] = updated
        sinks = dangling.main + dangling.correction
        change = delta.main + delta.correction
        iterations += 1
        converged = change <= tolerance
        if early_stop and converged:
            break
    return PageRankResult(ranks^, iterations, change, sinks, converged)
