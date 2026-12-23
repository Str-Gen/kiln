"""Planarity with positive and negative certificates. See docs/blue1/planarity.md."""

from .undirected_components import (
    UndirectedEdge,
    _incidence,
    connected_components,
)
from ._left_right import _Orientation, _Rotation, _Sides, _rows, _simple_planar


@fieldwise_init
struct PlanarityResult(Copyable, Movable):
    """Own a rotation or a Kuratowski edge set. Storage and copy O(1+V+E)."""

    var is_planar: Bool
    var rotation: List[List[Int]]
    var obstruction: List[Int]


def _face_successors(
    n: Int, edges: List[UndirectedEdge], rotation: List[List[Int]]
) raises -> Tuple[Int, List[Int]]:
    # Count one sphere per component, including one face per isolate.
    var labels = connected_components(n, edges)
    if len(rotation) != n:
        return (-1, [])
    var components = 0
    var faces = 0
    var total = 2 * len(edges)
    var successor = List[Int](length=total, fill=-1)
    var count = 0
    for v in range(n):
        components = max(components, labels[v] + 1)
        var k = len(rotation[v])
        if k > total - count:
            return (-1, [])
        count += k
        faces += Int(k == 0)
        for i in range(k):
            var d = rotation[v][i]
            var after = rotation[v][0 if i + 1 == k else i + 1]
            if d < 0 or d >= total or after < 0 or after >= total:
                return (-1, [])
            var source = edges[d // 2].u if d % 2 == 0 else edges[d // 2].v
            if source != v or successor[d ^ 1] >= 0:
                return (-1, [])
            successor[d ^ 1] = after
    if count != total:
        return (-1, [])
    # Both dart reversal and row successor are permutations.
    var seen = List[Bool](length=total, fill=False)
    for start in range(total):
        if seen[start]:
            continue
        faces += 1
        var d = start
        while not seen[d]:
            seen[d] = True
            d = successor[d]
    if n - len(edges) + faces != 2 * components:
        return (-1, [])
    return (components, successor^)


def is_planar_rotation(
    n: Int, edges: List[UndirectedEdge], rotation: List[List[Int]]
) raises -> Bool:
    """Check all darts and Euler's identity in O(1+V+E) time and space.

    Borrow all inputs. Invalid graph raises. Invalid rotations give False.
    Dart 2i leaves edge i's u, dart 2i+1 leaves v. Empty accepts [].
    """
    var check = _face_successors(n, edges, rotation)
    return check[0] >= 0


def is_kuratowski_subdivision(
    n: Int, edges: List[UndirectedEdge], ids: List[Int]
) raises -> Bool:
    """Check a subdivision of K5 or K3,3 in O(1+V+E) time and space.

    Borrow the graph and selected edge positions. Invalid graph raises.
    Empty, repeated, invalid or extraneous IDs give False.
    """
    var adj = _incidence(n, edges)
    if len(ids) < 9 or len(ids) > len(edges):
        return False
    var active = List[Bool](length=len(edges), fill=False)
    var degree = List[Int](length=n, fill=0)
    for i in ids:
        if i < 0 or i >= len(edges) or active[i]:
            return False
        active[i] = True
        degree[edges[i].u] += 1
        degree[edges[i].v] += 1

    var branch = List[Int](length=n, fill=-1)
    var vertices = List[Int]()
    for u in range(n):
        if degree[u] == 0 or degree[u] == 2:
            continue
        if degree[u] < 3 or degree[u] > 4 or len(vertices) == 6:
            return False
        branch[u] = len(vertices)
        vertices.append(u)
    var k = len(vertices)
    if k != 5 and k != 6:
        return False
    var neighbors = List[Int](length=k, fill=0)
    var used = 0
    for a in range(k):
        var u = vertices[a]
        if degree[u] != 9 - k:
            return False
        for first in adj[u]:
            if not active[first]:
                continue
            var e = first
            var v = u
            while True:
                active[e] = False
                used += 1
                v = edges[e]._other(v)
                if branch[v] >= 0:
                    break
                # An internal vertex has just one unused way out.
                e = -1
                for candidate in adj[v]:
                    if active[candidate]:
                        e = candidate
                        break
                if e < 0:
                    return False
            var b = branch[v]
            if b == a or neighbors[a] & (1 << b):
                return False
            neighbors[a] |= 1 << b
            neighbors[b] |= 1 << a
    if used != len(ids):
        return False
    if k == 6:
        # A simple cubic graph on six vertices is K3,3 exactly
        # when the neighbors of the first vertex form one side.
        var side = neighbors[0]
        for i in range(6):
            if side & (1 << i) and side & neighbors[i]:
                return False
    return True


struct _Bundles(Movable):
    """One simple edge (u < v) per non-loop pair, with original IDs."""

    var simple: List[UndirectedEdge]
    var ids: List[List[Int]]

    def __init__(out self, n: Int, edges: List[UndirectedEdge]) raises:
        var adj = _incidence(n, edges)
        var group = List[Int](length=n, fill=-1)
        var simple = List[UndirectedEdge](capacity=len(edges))
        var ids = List[List[Int]](capacity=len(edges))
        for u in range(n):
            var start = len(simple)
            for i in adj[u]:
                var v = edges[i]._other(u)
                if v <= u:
                    continue
                if group[v] < start:
                    group[v] = len(simple)
                    simple.append(UndirectedEdge(u, v))
                    ids.append(List[Int]())
                ids[group[v]].append(i)
        self.simple = simple^
        self.ids = ids^

    def expand(
        self, edges: List[UndirectedEdge], order: List[List[Int]]
    ) -> List[List[Int]]:
        var rotation = _rows(len(order))
        for i in range(len(edges)):
            if edges[i].u == edges[i].v:
                rotation[edges[i].u].append(2 * i)
                rotation[edges[i].u].append(2 * i + 1)
        for u in range(len(order)):
            for e in order[u]:
                var k = len(self.ids[e])
                for j in range(k):
                    # Opposite orders bound the parallel digons.
                    var i = self.ids[e][
                        j if u == self.simple[e].u else k - 1 - j
                    ]
                    rotation[u].append(2 * i + Int(edges[i].v == u))
        return rotation^


def _kernel(
    n: Int, bundles: _Bundles
) raises -> Tuple[Int, List[UndirectedEdge], List[List[Int]]]:
    # Strip leaf edges, then represent each maximal degree-two path
    # by one edge. Loops, duplicate paths and pure cycles are harmless.
    var adj = _incidence(n, bundles.simple)
    var live = List[Bool](length=len(bundles.simple), fill=True)
    var degree = List[Int](capacity=n)
    var todo = List[Int](capacity=n)
    for u in range(n):
        degree.append(len(adj[u]))
        if degree[u] == 1:
            todo.append(u)
    while len(todo):
        var u = todo.pop()
        for i in adj[u]:
            if live[i]:
                live[i] = False
                var v = bundles.simple[i]._other(u)
                degree[u] -= 1
                degree[v] -= 1
                if degree[v] == 1:
                    todo.append(v)
    var branch = List[Int](length=n, fill=-1)
    var size = 0
    for u in range(n):
        if degree[u] > 2:
            branch[u] = size
            size += 1
    var mark = List[Int](length=n, fill=-1)
    var arcs = List[UndirectedEdge](capacity=len(live))
    var paths = List[List[Int]](capacity=len(live))
    for u in range(n):
        if branch[u] < 0:
            continue
        for first in adj[u]:
            if not live[first]:
                continue
            var path = List[Int]()
            var v = u
            var e = first
            while True:
                live[e] = False
                path.append(bundles.ids[e][0])
                v = bundles.simple[e]._other(v)
                if branch[v] >= 0:
                    break
                e = -1
                for candidate in adj[v]:
                    if live[candidate]:
                        e = candidate
                        break
                if e < 0:
                    raise Error("incomplete subdivision path")
            if v != u and mark[v] != u:
                mark[v] = u
                arcs.append(UndirectedEdge(branch[u], branch[v]))
                paths.append(path^)
    return (size, arcs^, paths^)


def _obstruction(n: Int, bundles: _Bundles) raises -> List[Int]:
    var kernel = _kernel(n, bundles)
    var b = kernel[0]
    if b < 5:
        raise Error("nonplanar kernel too small")
    # Keep a nonplanar union of a prefix and proved necessary edges.
    # Density lets us discard a long suffix before the first probe.
    var stop = min(len(kernel[1]), 3 * b - 5)
    var essential = List[Int](capacity=stop)
    var trial = List[UndirectedEdge](capacity=stop)
    var step = 1
    while stop:
        var cut = min(step, stop)
        trial.clear()
        for i in range(stop - cut):
            trial.append(kernel[1][i].copy())
        for i in essential:
            trial.append(kernel[1][i].copy())
        if not _simple_planar(b, trial):
            stop -= cut
            step = 2 * cut
        elif cut == 1:
            stop -= 1
            essential.append(stop)
            step = 1
        else:
            step = cut // 2
    var witness = List[Int]()
    for i in essential:
        for edge in kernel[2][i]:
            witness.append(edge)
    return witness^


def planarity(n: Int, edges: List[UndirectedEdge]) raises -> PlanarityResult:
    """Certify a borrowed undirected multigraph, including loops and repeats.

    Empty is planar. Reject invalid graph sizes or endpoints. Own all
    output. O(1+V+E) time on planar inputs and space on all inputs.
    Negative certificates take O(1+V+E+B²) worst-case time with B
    branching vertices after leaf removal in the simple graph.
    """
    var bundles = _Bundles(n, edges)
    var m = len(bundles.simple)
    if n < 3 or m <= 3 * n - 6:
        var g = _Orientation(n, bundles.simple)
        var sides = _Sides(m)
        if sides.consistent(g):
            sides.resolve()
            var embedding = _Rotation(n, m)
            var rotation = bundles.expand(edges, embedding.embed(g, sides.side))
            if not is_planar_rotation(n, edges, rotation):
                raise Error("invalid planarity rotation")
            return PlanarityResult(True, rotation^, [])
    var ids = _obstruction(n, bundles)
    if not is_kuratowski_subdivision(n, edges, ids):
        raise Error("invalid nonplanarity witness")
    return PlanarityResult(False, [], ids^)
