"""Linear minimum-degree peeling. See docs/blue1/core_numbers.md."""

from .simple_undirected_graph import SimpleUndirectedGraph


struct _DegreeBuckets(Movable):
    """One doubly linked list per degree. A negative degree means removed."""

    var _head: List[Int]
    var _next: List[Int]
    var _prev: List[Int]
    var _degree: List[Int]
    var _minimum: Int

    def __init__(out self, g: SimpleUndirectedGraph) raises:
        var n = g.vertex_count()
        self._head = List[Int](length=n, fill=-1)
        self._next = List[Int](length=n, fill=-1)
        self._prev = List[Int](length=n, fill=-1)
        self._degree = List[Int](length=n, fill=-1)
        self._minimum = 0
        for v in range(n):
            self._push(v, g.degree(v))

    def _push(mut self, u: Int, d: Int):
        var first = self._head[d]
        self._next[u] = first
        self._prev[u] = -1
        if first != -1:
            self._prev[first] = u
        self._head[d] = u
        self._degree[u] = d
        self._minimum = min(self._minimum, d)

    def _unlink(mut self, u: Int):
        var prev = self._prev[u]
        var following = self._next[u]
        if prev == -1:
            self._head[self._degree[u]] = following
        else:
            self._next[prev] = following
        if following != -1:
            self._prev[following] = prev
        self._degree[u] = -1

    def take_min(mut self, g: SimpleUndirectedGraph) raises -> Tuple[Int, Int]:
        # Called once per vertex with the original immutable graph.
        while self._head[self._minimum] == -1:
            self._minimum += 1
        var degree = self._minimum
        var u = self._head[degree]
        self._unlink(u)
        for v in g.neighbors(u):
            var d = self._degree[v]
            if d >= 0:
                self._unlink(v)
                self._push(v, d - 1)
        return (u, degree)


def core_numbers(g: SimpleUndirectedGraph) raises -> List[Int]:
    """Own each vertex's largest minimum subgraph degree.

    O(V+E+1) worst-case time and O(V+1) storage. Borrow g. Empty
    input gives an empty List and isolated vertices have core zero.
    """
    var n = g.vertex_count()
    var buckets = _DegreeBuckets(g)
    var result = List[Int](length=n, fill=0)
    var k = 0
    for _ in range(n):
        var u, d = buckets.take_min(g)
        k = max(k, d)
        result[u] = k
    return result^
