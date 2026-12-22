"""Sparse bijection search. See docs/blue1/graph_isomorphism.md."""

from .graph import DirectedGraph, CSRGraph, _MAX_VERTICES
from .graph_transpose import GraphTranspose


enum IsomorphismStatus(Equatable, ImplicitlyCopyable, Writable):
    """Only different rules out every bijection."""

    case isomorphic
    case different
    case exhausted

    def __eq__(self, other: Self) -> Bool:
        return self._get_enum_discriminant() == other._get_enum_discriminant()


@fieldwise_init
struct IsomorphismResult(Copyable, Movable):
    """Own a left-to-right mapping on success. Copy O(1+mapping size)."""

    var status: IsomorphismStatus
    var mapping: List[Int]
    var trials: Int


comptime _Signature = Tuple[Int, Int, Int]


def _before(a: _Signature, b: _Signature) -> Bool:
    if a[0] != b[0]:
        return a[0] < b[0]
    if a[1] != b[1]:
        return a[1] < b[1]
    return a[2] < b[2]


struct _Shape(Movable):
    var reverse: GraphTranspose
    var neighbors: List[List[Int]]
    var degree: List[_Signature]

    def __init__[G: DirectedGraph](out self, g: G) raises:
        var rev = GraphTranspose(g)
        var n = g.vertex_count()
        var marked = List[Int](length=n, fill=-1)
        var rows = List[List[Int]](capacity=n)
        var degree = List[_Signature](capacity=n)
        for u in range(n):
            var row = List[Int]()
            var loops = 0
            marked[u] = u
            var outgoing = g.out_degree(u)
            var incoming = rev.graph().out_degree(u)
            for i in range(outgoing + incoming):
                var v = g.neighbor_at(
                    u, i
                ) if i < outgoing else rev.graph().neighbor_at(u, i - outgoing)
                if i < outgoing and u == v:
                    loops += 1
                if marked[v] != u:
                    marked[v] = u
                    row.append(v)
            rows.append(row^)
            degree.append((outgoing, incoming, loops))
        self.reverse = rev^
        self.neighbors = rows^
        self.degree = degree^

    def signatures(self) -> List[_Signature]:
        var keys = self.degree.copy()
        sort[stable=True](keys, _before)
        return keys^

    def traversal(self, mut parent: List[Int]) -> List[Int]:
        # A nonroot image must be adjacent to its parent's image.
        var n = len(parent)
        var order = List[Int](capacity=n)
        var head = 0
        for root in range(n):
            if parent[root] >= 0:
                continue
            parent[root] = root
            order.append(root)
            while head < len(order):
                var u = order[head]
                head += 1
                for v in self.neighbors[u]:
                    if parent[v] < 0:
                        parent[v] = u
                        order.append(v)
        return order^


struct _Unused(Movable):
    """Circular order with sentinel n. Restore only in reverse removal order."""

    var prev: List[Int]
    var following: List[Int]

    def __init__(out self, n: Int):
        self.prev = List[Int](length=n + 1, fill=n)
        self.following = List[Int](length=n + 1, fill=0)
        for i in range(n):
            self.prev[i + 1] = i
            self.following[i] = i + 1

    def take(mut self, v: Int):
        self.following[self.prev[v]] = self.following[v]
        self.prev[self.following[v]] = self.prev[v]

    def restore(mut self, v: Int):
        self.following[self.prev[v]] = v
        self.prev[self.following[v]] = v


def _agrees[
    A: DirectedGraph, B: DirectedGraph
](
    a: A,
    b: B,
    u: Int,
    v: Int,
    image: List[Int],
    inverse: List[Int],
    mut counts: List[Int],
) raises -> Bool:
    # Accumulate multiplicities at assigned images, then consume them.
    # Only cells touched on the left can be nonzero. Always clear those.
    var pending = 0
    var ok = True
    for i in range(a.out_degree(u)):
        var w = image[a.neighbor_at(u, i)]
        if w >= 0:
            counts[w] += 1
            pending += 1
    for i in range(b.out_degree(v)):
        var w = b.neighbor_at(v, i)
        if inverse[w] >= 0:
            if counts[w] == 0:
                ok = False
                break
            counts[w] -= 1
            pending -= 1
    if pending:
        for i in range(a.out_degree(u)):
            var w = image[a.neighbor_at(u, i)]
            if w >= 0:
                counts[w] = 0
        return False
    return ok


def graph_isomorphism[
    A: DirectedGraph, B: DirectedGraph
](a: A, b: B, *, max_trials: Int) raises -> IsomorphismResult:
    """Compare borrowed stable digraphs preserving all arc multiplicities.

    Empty graphs match at zero cost. Reject negative limits and invalid
    graph sizes. Each target inspected costs a trial, including conflicts.
    With n vertices, m total arcs and maximum incident degree d, worst-case
    O(1+m+n log(n+1)+trials*(1+d)) time and O(n+m+1) storage. Unbounded
    search can take factorial time. See docs/blue1/graph_isomorphism.md.
    """
    comptime R = IsomorphismResult
    comptime S = IsomorphismStatus
    if max_trials < 0:
        raise Error("negative isomorphism limit")
    var n = a.vertex_count()
    if (
        n < 0
        or n > _MAX_VERTICES
        or b.vertex_count() < 0
        or b.vertex_count() > _MAX_VERTICES
    ):
        raise Error("invalid isomorphism graph size")
    if n != b.vertex_count():
        return R(S.different, [], 0)
    if n == 0:
        return R(S.isomorphic, [], 0)
    var left = _Shape(a)
    var right = _Shape(b)
    if left.signatures() != right.signatures():
        return R(S.different, [], 0)

    var parent = List[Int](length=n, fill=-1)
    var order = left.traversal(parent)
    var free = _Unused(n)
    var image = List[Int](length=n, fill=-1)
    var inverse = List[Int](length=n, fill=-1)
    var counts = List[Int](length=n, fill=0)
    var cursor = List[Int](length=n, fill=-1)
    var depth = 0
    var trials = 0
    while depth < n:
        var u = order[depth]
        var p = parent[u]
        var v = n
        if p == u:
            # At component roots, try each still unused vertex.
            v = free.following[n] if cursor[u] < 0 else cursor[u]
            if v < n:
                cursor[u] = free.following[v]
        else:
            var i = cursor[u] + 1
            if i < len(right.neighbors[image[p]]):
                v = right.neighbors[image[p]][i]
                cursor[u] = i
        if v == n:
            cursor[u] = -1
            if depth == 0:
                return R(S.different, [], trials)
            depth -= 1
            var last = order[depth]
            var undo = image[last]
            free.restore(undo)
            image[last] = -1
            inverse[undo] = -1
            continue
        if trials == max_trials:
            return R(S.exhausted, [], trials)
        trials += 1
        if inverse[v] >= 0 or left.degree[u] != right.degree[v]:
            continue
        if not _agrees(a, b, u, v, image, inverse, counts):
            continue
        if not _agrees(
            left.reverse.graph(),
            right.reverse.graph(),
            u,
            v,
            image,
            inverse,
            counts,
        ):
            continue
        image[u] = v
        inverse[v] = u
        free.take(v)
        depth += 1
    return R(S.isomorphic, image^, trials)
