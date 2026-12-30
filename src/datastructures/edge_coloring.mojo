"""Constructive edge coloring of simple graphs by alternating paths and fans."""

from .simple_undirected_graph import SimpleUndirectedGraph
from .undirected_components import UndirectedEdge, _incidence


@fieldwise_init
struct EdgeColoring(Copyable, Movable):
    """Owned parallel edge and color lists. Deep copy costs O(E+1).

    Visit lower endpoints in increasing order and higher neighbors in
    stored row order. Labels are in [0,color_count). Caller edits can
    invalidate the coloring or the association between the two lists.
    """

    var edges: List[UndirectedEdge]
    var colors: List[Int]
    var color_count: Int


struct _State(Movable):
    """A proper partial coloring while the edges of one center are added.

    _at[c] is the center's edge of color c. _free[v] is a color missing at
    v for every vertex except the center. _classes[c] lists the edges of
    color c, at most V/2, and _slot[i] is the place of edge i in its class.
    """

    var _edges: List[UndirectedEdge]
    var _rows: List[List[Int]]
    var _colors: List[Int]
    var _classes: List[List[Int]]
    var _slot: List[Int]
    var _at: List[Int]
    var _free: List[Int]
    var _used: List[Bool]
    var _fan: List[Int]
    var _rank: List[Int]
    # Incident edges in the two classes of an interchange, else -1.
    var _index: List[List[Int]]

    def __init__(
        out self, n: Int, var edges: List[UndirectedEdge], peak: Int
    ) raises:
        self._rows = _incidence(n, edges)
        self._colors = List[Int](length=len(edges), fill=-1)
        self._slot = List[Int](length=len(edges), fill=-1)
        self._edges = edges^
        self._classes = List[List[Int]](length=peak + 1, fill=List[Int]())
        self._at = List[Int](length=peak + 1, fill=-1)
        self._free = List[Int](length=n, fill=0)
        self._used = List[Bool](length=peak + 1, fill=False)
        self._fan = List[Int]()
        self._rank = List[Int](length=peak + 1, fill=-1)
        self._index = List[List[Int]](
            length=2, fill=List[Int](length=n, fill=-1)
        )

    def _paint(mut self, i: Int, color: Int):
        var old = self._colors[i]
        if old >= 0:
            ref members = self._classes[old]
            var last = members.pop()
            if last != i:
                members[self._slot[i]] = last
                self._slot[last] = self._slot[i]
        self._colors[i] = color
        self._slot[i] = len(self._classes[color])
        self._classes[color].append(i)

    def _mark(mut self, vertex: Int, value: Bool):
        for i in self._rows[vertex]:
            var c = self._colors[i]
            if c >= 0:
                self._used[c] = value

    def _refresh(mut self, vertex: Int):
        self._mark(vertex, True)
        var c = 0
        while self._used[c]:
            c += 1
        self._mark(vertex, False)
        self._free[vertex] = c

    def _path(self, start: Int, c: Int, d: Int, limit: Int) -> List[Int]:
        # Alternating edges from a vertex without c, by scanning rows.
        # An empty result means that more than limit entries were needed.
        var path = List[Int]()
        var vertex = start
        var wanted = d
        var scanned = 0
        while True:
            var found = -1
            for i in self._rows[vertex]:
                scanned += 1
                if self._colors[i] == wanted:
                    found = i
                    break
            if found < 0:
                return path^
            if scanned > limit:
                return List[Int]()
            path.append(found)
            vertex = self._edges[found]._other(vertex)
            wanted = c + d - wanted

    def _indexed_path(mut self, start: Int, c: Int, d: Int) -> List[Int]:
        # The same path in time linear in the two color classes.
        for side in range(2):
            for i in self._classes[c if side else d]:
                self._index[side][self._edges[i].u] = i
                self._index[side][self._edges[i].v] = i
        var path = List[Int]()
        var vertex = start
        var side = 0
        while self._index[side][vertex] >= 0:
            path.append(self._index[side][vertex])
            vertex = self._edges[path[len(path) - 1]]._other(vertex)
            side = 1 - side
        for side in range(2):
            for i in self._classes[c if side else d]:
                self._index[side][self._edges[i].u] = -1
                self._index[side][self._edges[i].v] = -1
        return path^

    def _interchange(mut self, center: Int, c: Int, d: Int) -> Int:
        # Swap c and d on the path that leaves the center by its d edge.
        # Return the far end, the only other vertex whose colors change.
        var limit = len(self._classes[c]) + len(self._classes[d])
        var path = self._path(center, c, d, limit)
        if not path:
            path = self._indexed_path(center, c, d)
        var vertex = center
        for i in path:
            vertex = self._edges[i]._other(vertex)
        var last = self._colors[path[len(path) - 1]]
        for i in path:
            self._paint(i, c + d - self._colors[i])
        self._free[vertex] = last
        self._at[c] = path[0]
        self._at[d] = -1
        return vertex

    def _rotate(mut self, center: Int, stop: Int, last: Int):
        # Give each fan edge up to stop the color missing at its leaf.
        # Every leaf but the first loses its old color in exchange.
        for j in range(stop + 1):
            var i = self._fan[j]
            var old = self._colors[i]
            var gained = last if j == stop else self._colors[self._fan[j + 1]]
            self._paint(i, gained)
            self._at[gained] = i
            if j:
                self._free[self._edges[i]._other(center)] = old
        self._refresh(self._edges[self._fan[0]]._other(center))

    def add(mut self, i: Int, c: Int):
        # c is the least color missing at the center.
        var center = self._edges[i].u
        var leaf = self._edges[i].v
        # Try a common missing color before building a fan.
        self._mark(leaf, True)
        var common = c
        while common < len(self._used) and (
            self._used[common] or self._at[common] >= 0
        ):
            common += 1
        self._mark(leaf, False)
        if common < len(self._used):
            self._paint(i, common)
            self._at[common] = i
            if self._free[leaf] == common:
                self._refresh(leaf)
            return

        # Each fan edge has the color recorded as free at the leaf before
        # it. Stop when that color is free at the center or repeats.
        self._fan.clear()
        self._fan.append(i)
        var d: Int
        while True:
            d = self._free[leaf]
            var next = self._at[d]
            if next < 0 or self._rank[d] >= 0:
                break
            self._rank[d] = len(self._fan)
            self._fan.append(next)
            leaf = self._edges[next]._other(center)
        var stop = len(self._fan) - 1
        if self._at[d] >= 0:
            # d is missing at two leaves, the last one and the one before
            # the fan edge of color d. After the swap d is missing at the
            # center and still at one of them. If the path ended at the
            # earlier leaf, c is missing there and keeps the fan valid.
            var before = self._rank[d] - 1
            var end = self._interchange(center, c, d)
            if self._edges[self._fan[before]]._other(center) != end:
                stop = before
        for j in range(1, len(self._fan)):
            self._rank[self._colors[self._fan[j]]] = -1
        self._rank[d] = -1
        self._rotate(center, stop, d)

    def begin(mut self, previous: Int, center: Int):
        if previous >= 0:
            self._refresh(previous)
            for j in self._rows[previous]:
                self._at[self._colors[j]] = -1
        for j in self._rows[center]:
            if self._colors[j] >= 0:
                self._at[self._colors[j]] = j


def edge_coloring(g: SimpleUndirectedGraph) raises -> EdgeColoring:
    """Assign distinct colors at each vertex using at most max_degree+1.

    Borrow g unchanged. An edgeless graph has zero colors. The result
    need not minimize color count. O(1+V+VE) worst-case total time,
    O(1+V+E) space including results. No recursion or dense V² table.
    """
    var n = g.vertex_count()
    var edges = List[UndirectedEdge](capacity=g.edge_count())
    var peak = 0
    for u in range(n):
        var neighbors = g.neighbors(u)
        peak = max(peak, len(neighbors))
        for v in neighbors:
            if u < v:
                edges.append(UndirectedEdge(u, v))
    var state = _State(n, edges.copy(), peak)
    var center = -1
    var first = 0
    for i in range(len(edges)):
        # Edges are grouped by their lesser endpoint. The set at one
        # center only grows, even when a fan changes individual labels.
        if center != edges[i].u:
            state.begin(center, edges[i].u)
            center = edges[i].u
            first = 0
        while state._at[first] >= 0:
            first += 1
        state.add(i, first)
    var count = 0
    for c in state._colors:
        count = max(count, c + 1)
    return EdgeColoring(edges^, state._colors.copy(), count)
