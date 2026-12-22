"""Reachable-pair mean shortest distance. See docs/blue1/mean_distance.md."""

from .graph import DirectedGraph, _MAX_VERTICES
from .graph_algorithms import breadth_first_search
from .simple_undirected_graph import SimpleUndirectedGraph
from .eccentricities import _Layers

comptime _Count = SIMD[DType.uint128, 1]


@fieldwise_init
struct MeanDistance(Copyable, Movable):
    """Owned exact distance sum, pair counts and optional Float64 mean."""

    var total: _Count
    var reachable: _Count
    var possible: _Count
    var mean: Optional[Float64]

    def _record(mut self, d: Int) raises:
        if _Count.max - self.total < _Count(d):
            raise Error("distance sum exceeds UInt128")
        self.total += _Count(d)
        self.reachable += 1

    def _finish(mut self, strict: Bool):
        if self.reachable and (not strict or self.reachable == self.possible):
            self.mean = Float64(self.total) / Float64(self.reachable)


def mean_distance[
    G: DirectedGraph
](g: G, strict: Bool = False) raises -> MeanDistance:
    """Ordered distinct pairs. Count reachable pairs, omitting unreachable.

    No mean if none reachable or strict and any unreachable. Borrow g.
    O(1+V(V+E)) time, O(1+V) extra space. Reject invalid vertex count or
    sum overflow. Self-loops and parallel arcs are allowed.
    """
    var n = g.vertex_count()
    if n < 0 or n > _MAX_VERTICES:
        raise Error("invalid graph size")
    var r = MeanDistance(0, 0, _Count(n) * _Count(max(0, n - 1)), None)
    for u in range(n):
        var bfs = breadth_first_search(g, u)
        for v in bfs.order:
            if u != v:
                r._record(bfs.distances[v])
    r._finish(strict)
    return r^


def mean_distance(
    g: SimpleUndirectedGraph, strict: Bool = False
) raises -> MeanDistance:
    """Unordered distinct pairs within connected components. Borrow g.

    No mean for zero reachable pairs or strict with missing pairs. Count
    each eligible pair once. O(1+Σ Vc(Vc+Ec)) time and O(1+V) additional
    space over components c. Raise on distance sum overflow.
    """
    var n = g.vertex_count()
    var r = MeanDistance(0, 0, _Count(n) * _Count(max(0, n - 1)) // 2, None)
    var bfs = _Layers(n)
    for u in range(n):
        bfs.visit(g, u)
        for i in range(bfs.count):
            var v = bfs.order[i]
            if u < v:
                r._record(bfs.distance[v])
    r._finish(strict)
    return r^
