"""Component radii, diameters and centers. See docs/blue1/eccentricities.md."""

from std.sys import size_of
from .simple_undirected_graph import SimpleUndirectedGraph


@fieldwise_init
struct ComponentExtremes(Copyable, Movable):
    """Minimum and maximum eccentricity and all minimizers by ascending ID."""

    var radius: Int
    var diameter: Int
    var centers: List[Int]


@fieldwise_init
struct Eccentricities(Copyable, Movable):
    """Owned eccentricities, smallest farthest IDs and dense component labels.

    Components appear in order of their minimum vertex. Copy in O(1+V).
    """

    var distances: List[Int]
    var farthest: List[Int]
    var labels: List[Int]
    var components: List[ComponentExtremes]


struct _Layers(Movable):
    var distance: List[Int]
    var order: List[Int]
    var count: Int

    def __init__(out self, n: Int):
        self.distance = List[Int](length=n, fill=-1)
        self.order = List[Int](length=n, fill=0)
        self.count = 0

    def visit(mut self, g: SimpleUndirectedGraph, start: Int) raises:
        # Clear only vertices touched by the preceding search.
        for i in range(self.count):
            self.distance[self.order[i]] = -1
        self.order[0] = start
        self.distance[start] = 0
        self.count = 1
        var head = 0
        while head < self.count:
            var u = self.order[head]
            head += 1
            for v in g.neighbors(u):
                if self.distance[v] < 0:
                    self.distance[v] = self.distance[u] + 1
                    self.order[self.count] = v
                    self.count += 1


def eccentricities(g: SimpleUndirectedGraph) raises -> Eccentricities:
    """Find farthest vertices within components of a borrowed simple graph.

    A singleton witnesses itself at distance zero. Empty returns empty
    lists. Reject oversized result storage. O(1+Σ Vc(Vc+Ec)) time and
    O(1+V) extra space where c ranges over connected components.
    """
    var n = g.vertex_count()
    if n > Int.max // size_of[ComponentExtremes]():
        raise Error("oversized component storage")
    var labels = List[Int](length=n, fill=-1)
    var distances = List[Int](capacity=n)
    var farthest = List[Int](capacity=n)
    var parts = List[ComponentExtremes](capacity=n)
    var bfs = _Layers(n)
    for u in range(n):
        bfs.visit(g, u)
        var fresh = labels[u] < 0
        var id = len(parts) if fresh else labels[u]
        var best = u
        for i in range(bfs.count):
            var v = bfs.order[i]
            if fresh:
                labels[v] = id
            if bfs.distance[v] > bfs.distance[best] or (
                bfs.distance[v] == bfs.distance[best] and v < best
            ):
                best = v
        var d = bfs.distance[best]
        distances.append(d)
        farthest.append(best)
        if fresh:
            parts.append(ComponentExtremes(d, d, []))
        else:
            parts[id].radius = min(parts[id].radius, d)
            parts[id].diameter = max(parts[id].diameter, d)
    for u in range(n):
        ref part = parts[labels[u]]
        if distances[u] == part.radius:
            part.centers.append(u)
    return Eccentricities(distances^, farthest^, labels^, parts^)
