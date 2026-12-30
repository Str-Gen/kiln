"""Exact maximum-weight matching in general graphs.

A dense primal-dual blossom method. See docs/blue1/weighted_matching.md.
"""

from .weighted_graph_algorithms import WeightedEdge

comptime _Wide = SIMD[DType.int128, 1]
comptime _UNREACHED = Int8(-1)
comptime _OUTER = Int8(0)
comptime _INNER = Int8(1)
# (n+1)^n and a weight sum must fit 256 bits with room for slacks.
comptime _ORDERED_VERTICES = 32


@fieldwise_init
struct WeightedMatching(Copyable, Movable):
    """Owned mate and original edge ID at each vertex, or both −1.

    A required but impossible perfect matching has feasible=False, zero
    total and all vertices exposed. Copy and storage are O(1+n).
    """

    var feasible: Bool
    var total_weight: _Wide
    var mate: List[Int]
    var edge_ids: List[Int]


@fieldwise_init
struct _Link(TrivialRegisterPassable):
    """An edge between vertices u and v, or no edge if u is −1."""

    var u: Int32
    var v: Int32


struct _BlossomSolver[dtype: DType](Movable):
    """Primal-dual search on nodes: n vertices, then reusable blossom IDs.

    dual[u]+dual[v]−2w(u,v), plus the duals of blossoms holding both ends,
    is nonnegative on every edge and zero on matched and tree edges. A live
    node has top equal to its outermost blossom, a free ID has top −1.
    """

    comptime W = SIMD[Self.dtype, 1]

    var n: Int
    var nodes: Int
    var limit: Int
    var weight: List[Self.W]
    # For each ordered pair of nodes an edge of least slack between them.
    var links: List[_Link]
    var dual: List[Self.W]
    var mate: List[Int]
    var slack: List[Int]
    var top: List[Int]
    var via: List[Int]
    var state: List[Int8]
    var mark: List[Int]
    var stamp: Int
    # Children of a blossom in cyclic order, base first, and the child
    # that holds each vertex.
    var cycle: List[List[Int]]
    var child: List[Int32]
    var queue: List[Int]

    def __init__(out self, n: Int, var weight: List[Self.W]):
        """Take an n by n symmetric matrix. Entries <= 0 mean no edge."""
        self.n = n
        self.nodes = n + n // 2
        self.limit = n
        var m = self.nodes
        var links = List[_Link](length=m * m, fill=_Link(-1, -1))
        var largest = Self.W(0)
        for u in range(n):
            for v in range(n):
                if weight[u * n + v] > 0:
                    links[u * m + v] = _Link(Int32(u), Int32(v))
                    largest = max(largest, weight[u * n + v])
        self.weight = weight^
        self.links = links^
        self.dual = List[Self.W](length=m, fill=largest)
        self.mate = List[Int](length=m, fill=-1)
        self.slack = List[Int](length=m, fill=-1)
        self.top = List[Int](length=m, fill=-1)
        for u in range(n):
            self.top[u] = u
        self.via = List[Int](length=m, fill=-1)
        self.state = List[Int8](length=m, fill=_UNREACHED)
        self.mark = List[Int](length=m, fill=0)
        self.stamp = 0
        self.cycle = List[List[Int]](capacity=m - n)
        for _ in range(m - n):
            self.cycle.append(List[Int]())
        self.child = List[Int32](length=(m - n) * n, fill=-1)
        self.queue = List[Int]()

    def link(self, x: Int, y: Int) -> _Link:
        return self.links[x * self.nodes + y]

    def gap(self, e: _Link) -> Self.W:
        """Twice-scaled slack of an edge between different outer nodes."""
        var u = Int(e.u)
        var v = Int(e.v)
        return self.dual[u] + self.dual[v] - 2 * self.weight[u * self.n + v]

    def offer_slack(mut self, u: Int, x: Int):
        var old = self.slack[x]
        if old < 0 or self.gap(self.link(u, x)) < self.gap(self.link(old, x)):
            self.slack[x] = u

    def find_slack(mut self, x: Int):
        """Recompute the closest outer vertex to node x. O(n)."""
        self.slack[x] = -1
        for u in range(self.n):
            if (
                self.link(u, x).u >= 0
                and self.top[u] != x
                and self.state[self.top[u]] == _OUTER
            ):
                self.offer_slack(u, x)

    def place[enqueue: Bool = False](mut self, x: Int, top: Int):
        """Set the outermost node of x and all its descendants, or queue
        its vertices instead."""
        var todo: List[Int] = [x]
        while todo:
            var y = todo.pop()
            comptime if not enqueue:
                self.top[y] = top
            if y >= self.n:
                for z in self.cycle[y - self.n]:
                    todo.append(z)
            elif enqueue:
                self.queue.append(y)

    def enqueue(mut self, x: Int):
        self.place[True](x, x)

    def even_position(mut self, b: Int, x: Int) -> Int:
        """Orient the cycle of b so child x has an even position."""
        ref cycle = self.cycle[b - self.n]
        var at = 0
        while cycle[at] != x:
            at += 1
        if at % 2 == 0:
            return at
        var i = 1
        var j = len(cycle) - 1
        while i < j:
            cycle.swap_elements(i, j)
            i += 1
            j -= 1
        return len(cycle) - at

    def set_mate(mut self, x: Int, y: Int):
        """Match node x along its link to y, rotating nested blossoms."""
        var todo: List[Tuple[Int, Int]] = [(x, y)]
        while todo:
            var a, b = todo.pop()
            var e = self.link(a, b)
            self.mate[a] = Int(e.v)
            if a < self.n:
                continue
            var row = a - self.n
            var base = Int(self.child[row * self.n + Int(e.u)])
            var at = self.even_position(a, base)
            var rotated = List[Int](capacity=len(self.cycle[row]))
            for i in range(at, len(self.cycle[row])):
                rotated.append(self.cycle[row][i])
            for i in range(at):
                var c = self.cycle[row][i]
                rotated.append(c)
                todo.append((c, self.cycle[row][i ^ 1]))
            todo.append((base, b))
            self.cycle[row] = rotated^

    def outer_mate(self, x: Int) -> Int:
        return -1 if self.mate[x] < 0 else self.top[self.mate[x]]

    def augment(mut self, var x: Int, var y: Int):
        """Flip the tree path from outer node x to its root, x taking y."""
        while True:
            var next = self.outer_mate(x)
            self.set_mate(x, y)
            if next < 0:
                return
            var up = self.top[self.via[next]]
            self.set_mate(next, up)
            x = up
            y = next

    def common(mut self, var x: Int, var y: Int) -> Int:
        """Lowest common outer ancestor, or −1 for different trees."""
        self.stamp += 1
        while x >= 0 or y >= 0:
            if x >= 0:
                if self.mark[x] == self.stamp:
                    return x
                self.mark[x] = self.stamp
                x = self.outer_mate(x)
                if x >= 0:
                    x = self.top[self.via[x]]
            swap(x, y)
        return -1

    def shrink(mut self, x: Int, base: Int, y: Int):
        """Contract the cycle closed by an edge between x and y. O(n) per
        child."""
        var n = self.n
        var m = self.nodes
        var b = n
        while b < self.limit and self.top[b] >= 0:
            b += 1
        self.limit = max(self.limit, b + 1)
        self.dual[b] = 0
        self.state[b] = _OUTER
        self.mate[b] = self.mate[base]
        var cycle = List[Int]()
        var z = x
        while z != base:
            var inner = self.outer_mate(z)
            cycle.append(z)
            cycle.append(inner)
            self.enqueue(inner)
            z = self.top[self.via[inner]]
        cycle.append(base)
        cycle.reverse()
        z = y
        while z != base:
            var inner = self.outer_mate(z)
            cycle.append(z)
            cycle.append(inner)
            self.enqueue(inner)
            z = self.top[self.via[inner]]
        for i in range(self.limit):
            self.links[b * m + i] = _Link(-1, -1)
            self.links[i * m + b] = _Link(-1, -1)
        var row = (b - n) * n
        for c in cycle:
            for i in range(self.limit):
                var e = self.link(c, i)
                if e.u < 0:
                    continue
                var old = self.link(b, i)
                if old.u < 0 or self.gap(e) < self.gap(old):
                    self.links[b * m + i] = e
                    self.links[i * m + b] = _Link(e.v, e.u)
            if c < n:
                self.child[row + c] = Int32(c)
            else:
                for v in range(n):
                    if self.child[(c - n) * n + v] >= 0:
                        self.child[row + v] = Int32(c)
        # Vertices outside must not keep an owner from a former use of b.
        self.cycle[b - n] = cycle^
        self.place(b, b)
        for v in range(n):
            if self.top[v] != b:
                self.child[row + v] = -1
        self.find_slack(b)

    def expand(mut self, b: Int):
        """Dissolve an inner blossom of zero dual, keeping the tree path."""
        var n = self.n
        var children = self.cycle[b - n].copy()
        for c in children:
            self.place(c, c)
        var entry = self.link(b, self.via[b]).u
        var first = Int(self.child[(b - n) * n + Int(entry)])
        var at = self.even_position(b, first)
        children = self.cycle[b - n].copy()
        for i in range(0, at, 2):
            var inner = children[i]
            var outer = children[i + 1]
            self.via[inner] = Int(self.link(outer, inner).u)
            self.state[inner] = _INNER
            self.state[outer] = _OUTER
            self.slack[inner] = -1
            self.find_slack(outer)
            self.enqueue(outer)
        self.state[first] = _INNER
        self.via[first] = self.via[b]
        for i in range(at + 1, len(children)):
            self.state[children[i]] = _UNREACHED
            self.find_slack(children[i])
        self.top[b] = -1

    def use(mut self, e: _Link) -> Bool:
        """Grow, shrink or augment along a tight edge from an outer node.
        Return True after augmenting."""
        var x = self.top[Int(e.u)]
        var y = self.top[Int(e.v)]
        if self.state[y] == _UNREACHED:
            self.via[y] = Int(e.u)
            self.state[y] = _INNER
            var outer = self.outer_mate(y)
            self.slack[y] = -1
            self.slack[outer] = -1
            self.state[outer] = _OUTER
            self.enqueue(outer)
        elif self.state[y] == _OUTER:
            var base = self.common(x, y)
            if base < 0:
                self.augment(x, y)
                self.augment(y, x)
                return True
            self.shrink(x, base, y)
        return False

    def stage(mut self) -> Bool:
        """Augment once with all exposed nodes as roots. O(n^2).

        Return False when the matching has maximum weight.
        """
        var n = self.n
        self.queue.clear()
        for x in range(self.limit):
            self.state[x] = _UNREACHED
            self.slack[x] = -1
        for x in range(self.limit):
            if self.top[x] == x and self.mate[x] < 0:
                self.via[x] = -1
                self.state[x] = _OUTER
                self.enqueue(x)
        if not self.queue:
            return False
        while True:
            while self.queue:
                var u = self.queue.pop()
                if self.state[self.top[u]] == _INNER:
                    continue
                for v in range(n):
                    var e = self.link(u, v)
                    if e.u < 0 or self.top[u] == self.top[v]:
                        continue
                    if self.gap(e) == 0:
                        if self.use(e):
                            return True
                    else:
                        self.offer_slack(u, self.top[v])

            # The largest dual change that keeps every constraint.
            var step = Self.W.max
            for x in range(self.limit):
                if self.top[x] != x:
                    continue
                if x >= n and self.state[x] == _INNER:
                    step = min(step, self.dual[x] >> 1)
                if self.slack[x] >= 0 and self.state[x] != _INNER:
                    var gap = self.gap(self.link(self.slack[x], x))
                    if self.state[x] == _OUTER:
                        gap >>= 1
                    step = min(step, gap)
            for u in range(n):
                if self.state[self.top[u]] == _OUTER and self.dual[u] <= step:
                    # Exposed vertices share the least dual, now zero.
                    return False
            for x in range(self.limit):
                if x < n:
                    var state = self.state[self.top[x]]
                    if state == _OUTER:
                        self.dual[x] -= step
                    elif state == _INNER:
                        self.dual[x] += step
                elif self.top[x] == x:
                    if self.state[x] == _OUTER:
                        self.dual[x] += 2 * step
                    elif self.state[x] == _INNER:
                        self.dual[x] -= 2 * step

            for x in range(self.limit):
                var u = self.slack[x]
                if self.top[x] == x and u >= 0 and self.top[u] != x:
                    var e = self.link(u, x)
                    if self.gap(e) == 0 and self.use(e):
                        return True
            for b in range(n, self.limit):
                if (
                    self.top[b] == b
                    and self.state[b] == _INNER
                    and self.dual[b] == 0
                ):
                    self.expand(b)


def _solve[
    dtype: DType
](
    n: Int,
    edges: List[WeightedEdge],
    ids: List[Int],
    perfect: Bool,
    ordered: Bool,
) -> List[Int]:
    """Return the mates of an optimum for the reduced simple graph."""
    comptime W = SIMD[dtype, 1]
    # With place values (n+1)^(n-1-u), subtract mate+1 at each lower
    # endpoint u. One unit of true weight outweighs all of these digits.
    var place = List[W](length=n, fill=0)
    var unit = W(1)
    if ordered:
        for u in range(n - 1, -1, -1):
            place[u] = unit
            unit *= W(n + 1)
    var weight = List[W](length=n * n, fill=0)
    var largest = W(0)
    for u in range(n):
        for v in range(u + 1, n):
            var id = ids[u * n + v]
            if id >= 0:
                var w = W(edges[id].weight) * unit - W(v + 1) * place[u]
                weight[u * n + v] = w
                largest = max(largest, w if w > 0 else -w)
    # A bonus above any weight difference makes cardinality come first.
    var bonus = W(n) * largest + 1 if perfect else W(0)
    for u in range(n):
        for v in range(u + 1, n):
            if ids[u * n + v] >= 0:
                weight[u * n + v] += bonus
                weight[v * n + u] = weight[u * n + v]
    var solver = _BlossomSolver[dtype](n, weight^)
    while solver.stage():
        pass
    var mate = List[Int](capacity=n)
    for v in range(n):
        mate.append(solver.mate[v])
    return mate^


def weighted_matching(
    n: Int, edges: List[WeightedEdge], *, require_perfect: Bool = False
) raises -> WeightedMatching:
    """Maximize undirected weight, optionally requiring all vertices paired.

    Borrow input. Reject a negative or unrepresentable n and endpoints
    outside [0,n). Ignore loops. Empty is feasible. Up to 32 vertices, ties
    at the least vertex prefer exposure, then the smallest mate. Larger
    graphs return any optimum, deterministically. The earliest
    maximum-weight parallel edge is reported. O(1+E+n³) worst-case time,
    O(1+n²) space.
    """
    if n < 0 or (n > 0 and n > Int.max // 64 // n):
        raise Error("invalid weighted matching vertex count")
    for e in edges:
        if (
            min(e.source, e.destination) < 0
            or max(e.source, e.destination) >= n
        ):
            raise Error("weighted matching endpoint out of range")
    var ids = List[Int](length=n * n, fill=-1)
    for i in range(len(edges)):
        ref e = edges[i]
        var u = min(e.source, e.destination)
        var v = max(e.source, e.destination)
        if u == v:
            continue
        var at = u * n + v
        if ids[at] < 0 or e.weight > edges[ids[at]].weight:
            ids[at] = i
    var exposed = List[Int](length=n, fill=-1)
    if require_perfect and n % 2:
        return WeightedMatching(False, 0, exposed.copy(), exposed^)
    var mate: List[Int]
    if n <= _ORDERED_VERTICES:
        mate = _solve[DType.int256](n, edges, ids, require_perfect, True)
    else:
        mate = _solve[DType.int128](n, edges, ids, require_perfect, False)
    if require_perfect and -1 in mate:
        return WeightedMatching(False, 0, exposed.copy(), exposed^)
    var total = _Wide(0)
    var edge_ids = exposed^
    for u in range(n):
        var v = mate[u]
        if v >= 0:
            edge_ids[u] = ids[min(u, v) * n + max(u, v)]
            if u < v:
                total += _Wide(edges[edge_ids[u]].weight)
    return WeightedMatching(True, total, mate^, edge_ids^)
