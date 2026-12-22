"""Nearest marked vertices by centroid decomposition. See docs/blue1/centroid_marks.md."""

from std.sys import size_of
from .tree_queries import RootedForest
from .forest_centroids import _balanced
from .ordered_map import OrderedMap
from .lexicographic_index import CompositeKey

comptime _Key = CompositeKey[Int, Int]
comptime _Marks = OrderedMap[_Key, Bool]


@fieldwise_init
struct NearestMark(Copyable, Movable):
    """Owned marked vertex ID and distance in original edges."""

    var vertex: Int
    var distance: Int


@fieldwise_init
struct _Step(Copyable, Movable):
    var center: Int
    var distance: Int


def _walk(
    start: Int,
    edges: List[List[Int]],
    cut: List[Bool],
    mut parent: List[Int],
    mut distance: List[Int],
    mut order: List[Int],
):
    # Deleting centers leaves an undirected forest. Skipping the
    # incoming edge suffices, even when reusing old scratch arrays.
    order.clear()
    order.append(start)
    parent[start] = -1
    distance[start] = 0
    var i = 0
    while i < len(order):
        var u = order[i]
        i += 1
        for v in edges[u]:
            if v != parent[u] and not cut[v]:
                order.append(v)
                parent[v] = u
                distance[v] = distance[u] + 1


def _decompose(f: RootedForest, mut paths: List[List[_Step]]) -> Int:
    var n = len(f)
    var edges = List[List[Int]](capacity=n)
    var todo = List[Int](capacity=n)
    for _ in range(n):
        edges.append(List[Int]())
        paths.append(List[_Step]())
    for i in range(n):
        var p = f._parents[i]
        if p < 0:
            todo.append(i)
        else:
            edges[p].append(i)
            edges[i].append(p)
    var cut = List[Bool](length=n, fill=False)
    var parent = List[Int](length=n, fill=-1)
    var size = List[Int](length=n, fill=0)
    var largest = List[Int](length=n, fill=0)
    var dist = List[Int](length=n, fill=0)
    var order = List[Int](capacity=n)
    var height = 0
    while len(todo):
        var start = todo.pop()
        _walk(start, edges, cut, parent, dist, order)
        for v in order:
            size[v] = 1
            largest[v] = 0
        var center = n
        for i in range(len(order) - 1, -1, -1):
            var v = order[i]
            var p = parent[v]
            if p >= 0:
                largest[p] = max(largest[p], size[v])
                size[p] += size[v]
            if _balanced(len(order), size[v], largest[v]):
                center = min(center, v)
        _walk(center, edges, cut, parent, dist, order)
        for v in order:
            paths[v].append(_Step(center, dist[v]))
        height = max(height, len(paths[center]))
        cut[center] = True
        for v in edges[center]:
            if not cut[v]:
                todo.append(v)
    return height


struct CentroidMarks(Copyable, Movable, Sized):
    """Toggle vertices and find their nearest marked neighbors.

    O(1+n log(n+1)) construction and space, all vertices initially
    unmarked. Snapshot topology and own all state. No borrowed views.
    """

    var _paths: List[List[_Step]]
    var _height: Int
    var _marked: List[Bool]
    var _sets: List[_Marks]
    var _best: List[Optional[NearestMark]]

    def __init__(out self, parents: List[Int]) raises:
        """Borrow valid parents (-1 roots). Empty is valid. Reject cycles,
        invalid IDs and unrepresentable buffers.
        """
        var n = len(parents)
        comptime slot = max(
            size_of[_Marks](),
            size_of[Optional[NearestMark]](),
            size_of[List[_Step]](),
            size_of[List[Int]](),
        )
        if n > Int.max // slot:
            raise Error("centroid index exceeds storage")
        var f = RootedForest(parents)
        self._paths = List[List[_Step]](capacity=n)
        self._height = _decompose(f, self._paths)
        self._marked = List[Bool](length=n, fill=False)
        self._sets = List[_Marks](capacity=n)
        for _ in range(n):
            self._sets.append(_Marks())
        self._best = List[Optional[NearestMark]](length=n, fill=None)

    def __len__(self) -> Int:
        """Vertex count in O(1)."""
        return len(self._paths)

    def height(self) -> Int:
        """Maximum levels, zero for empty, in O(1)."""
        return self._height

    def _check(self, v: Int) raises:
        if v < 0 or v >= len(self):
            raise Error("invalid centroid vertex")

    def levels(self, v: Int) raises -> Int:
        """Read the number of centers above and including v. Invalid ID raises. O(1).
        """
        self._check(v)
        return len(self._paths[v])

    def marked(self, v: Int) raises -> Bool:
        """Read current membership in O(1). Invalid ID raises."""
        self._check(v)
        return self._marked[v]

    def toggle(mut self, v: Int) raises -> Bool:
        """Flip membership, returning new state. Reject invalid ID before edits.

        O(log²(n+1)) worst time. Empty buckets retain no historical keys.
        """
        self._check(v)
        var on = not self._marked[v]
        for step in self._paths[v]:
            var c = step.center
            var key = _Key(step.distance, v)
            if on:
                _ = self._sets[c].insert_or_assign(key^, True)
            else:
                _ = self._sets[c].remove(key)
            var entry = self._sets[c].lower_bound(_Key(0, 0))
            if entry:
                ref first = entry.value().key
                self._best[c] = NearestMark(first.second, first.first)
            else:
                self._best[c] = None
        self._marked[v] = on
        return on

    def nearest(self, v: Int) raises -> Optional[NearestMark]:
        """Minimize edge distance, then ID. None if no mark in component.

        Include self. Invalid ID raises. O(log(n+1)) time and O(1) scratch.
        """
        self._check(v)
        var best = len(self)
        var id = -1
        for step in self._paths[v]:
            ref mark = self._best[step.center]
            if mark:
                var score = step.distance + mark.value().distance
                var u = mark.value().vertex
                if score < best or (score == best and u < id):
                    best = score
                    id = u
        if id < 0:
            return None
        return NearestMark(id, best)
