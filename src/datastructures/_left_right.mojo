"""Iterative left-right planarity for simple graphs. See docs/blue1/planarity.md."""

from .undirected_components import UndirectedEdge, _incidence


def _rows(n: Int) -> List[List[Int]]:
    var rows = List[List[Int]](capacity=n)
    for _ in range(n):
        rows.append(List[Int]())
    return rows^


struct _Orientation(Movable):
    """Orient once on first use. Edges lead to a child or an ancestor."""

    var depth: List[Int]
    var entering: List[Int]
    var tail: List[Int]
    var tip: List[Int]
    var low: List[Int]
    var second: List[Int]

    def __init__(out self, n: Int, edges: List[UndirectedEdge]) raises:
        var m = len(edges)
        self.depth = List[Int](length=n, fill=-1)
        self.entering = List[Int](length=n, fill=-1)
        self.tail = List[Int](length=m, fill=-1)
        self.tip = List[Int](length=m, fill=-1)
        self.low = List[Int](length=m, fill=0)
        self.second = List[Int](length=m, fill=0)
        var adj = _incidence(n, edges)
        var cursor = List[Int](length=n, fill=0)
        var stack = List[Int](capacity=n)
        for root in range(n):
            if self.depth[root] >= 0:
                continue
            self.depth[root] = 0
            stack.append(root)
            while len(stack):
                var u = stack[len(stack) - 1]
                if cursor[u] == len(adj[u]):
                    _ = stack.pop()
                    if self.entering[u] >= 0:
                        self._propagate(self.entering[u])
                    continue
                var e = adj[u][cursor[u]]
                cursor[u] += 1
                if self.tail[e] >= 0:
                    continue
                var v = edges[e]._other(u)
                self.tail[e] = u
                self.tip[e] = v
                self.second[e] = self.depth[u]
                if self.depth[v] < 0:
                    self.low[e] = self.depth[u]
                    self.entering[v] = e
                    self.depth[v] = self.depth[u] + 1
                    stack.append(v)
                else:
                    self.low[e] = self.depth[v]
                    self._propagate(e)

    def _propagate(mut self, e: Int):
        # Merge the two lowest distinct return heights, capped by
        # the parent edge's own starting depth.
        var p = self.entering[self.tail[e]]
        if p < 0:
            return
        if self.low[e] < self.low[p]:
            self.second[p] = min(self.low[p], self.second[e])
            self.low[p] = self.low[e]
        elif self.low[e] == self.low[p]:
            self.second[p] = min(self.second[p], self.second[e])
        else:
            self.second[p] = min(self.second[p], self.low[e])

    def ordered(self, side: List[Int]) -> List[List[Int]]:
        # Stable bucket order by signed nesting depth. DFS depth
        # cannot exceed the number of edges or the number of vertices.
        var n = len(self.depth)
        var m = len(self.tip)
        var zero = 2 * min(n, m) + 1
        var first = List[Int](length=2 * zero + 1, fill=-1)
        var following = List[Int](length=m, fill=-1)
        for e in range(m - 1, -1, -1):
            var chordal = self.second[e] < self.depth[self.tail[e]]
            var key = zero + side[e] * (2 * self.low[e] + Int(chordal))
            following[e] = first[key]
            first[key] = e
        var rows = _rows(n)
        for start in first:
            var e = start
            while e >= 0:
                rows[self.tail[e]].append(e)
                e = following[e]
        return rows^


@fieldwise_init
struct _Interval(ImplicitlyCopyable):
    """A same-side chain ordered from deep return to shallow return."""

    var shallow: Int
    var deep: Int

    def conflicts(self, low: List[Int], e: Int) -> Bool:
        return self.deep >= 0 and low[self.deep] > low[e]

    def extend(mut self, older: Self, mut link: List[Int]):
        if older.shallow < 0:
            return
        if self.shallow < 0:
            self.deep = older.deep
        else:
            link[self.shallow] = older.deep
        self.shallow = older.shallow

    def trim(
        mut self,
        tip: List[Int],
        u: Int,
        opposite: Int,
        mut link: List[Int],
        mut side: List[Int],
    ):
        while self.deep >= 0 and tip[self.deep] == u:
            self.deep = link[self.deep]
        if self.deep < 0 and self.shallow >= 0:
            link[self.shallow] = opposite
            side[self.shallow] = -1
            self.shallow = -1


@fieldwise_init
struct _Conflict(ImplicitlyCopyable):
    """Opposite intervals. The entire pair can still be flipped."""

    var left: _Interval
    var right: _Interval

    def lowest(self, low: List[Int]) -> Int:
        var l = self.left.shallow
        var r = self.right.shallow
        if l < 0:
            return low[r]
        if r < 0:
            return low[l]
        return min(low[l], low[r])


struct _Sides(Movable):
    var side: List[Int]
    var link: List[Int]
    var anchor: List[Int]
    var base: List[Int]
    var pairs: List[_Conflict]

    def __init__(out self, m: Int):
        self.side = List[Int](length=m, fill=1)
        self.link = List[Int](length=m, fill=-1)
        self.anchor = List[Int](length=m, fill=-1)
        self.base = List[Int](length=m, fill=0)
        self.pairs = List[_Conflict](capacity=m)

    def _integrate(mut self, g: _Orientation, e: Int, first: Bool) -> Bool:
        var u = g.tail[e]
        if g.low[e] >= g.depth[u]:
            return True
        var p = g.entering[u]
        if first:
            self.anchor[p] = self.anchor[e]
            return True

        # The new branch's higher returns must all agree. Those at
        # the common lowpoint can be aligned with the first branch.
        var joined = _Conflict(_Interval(-1, -1), _Interval(-1, -1))
        while len(self.pairs) > self.base[e]:
            var q = self.pairs.pop()
            if q.left.shallow >= 0:
                swap(q.left, q.right)
            if q.left.shallow >= 0:
                return False
            if g.low[q.right.shallow] > g.low[p]:
                joined.right.extend(q.right, self.link)
            else:
                self.link[q.right.shallow] = self.anchor[p]

        # Place conflicting earlier returns on the other side. If
        # both intervals conflict, no flip can separate the branches.
        while len(self.pairs):
            var q = self.pairs[len(self.pairs) - 1]
            if q.right.conflicts(g.low, e):
                swap(q.left, q.right)
            elif not q.left.conflicts(g.low, e):
                break
            if q.right.conflicts(g.low, e):
                return False
            _ = self.pairs.pop()
            joined.right.extend(q.right, self.link)
            joined.left.extend(q.left, self.link)
        if joined.left.shallow >= 0 or joined.right.shallow >= 0:
            self.pairs.append(joined)
        return True

    def _finish(mut self, g: _Orientation, e: Int) raises:
        var u = g.tail[e]
        while (
            len(self.pairs)
            and self.pairs[len(self.pairs) - 1].lowest(g.low) == g.depth[u]
        ):
            var old = self.pairs.pop()
            if old.left.shallow >= 0:
                self.side[old.left.shallow] = -1
        if len(self.pairs):
            var q = self.pairs.pop()
            q.left.trim(g.tip, u, q.right.shallow, self.link, self.side)
            q.right.trim(g.tip, u, q.left.shallow, self.link, self.side)
            self.pairs.append(q)
        if g.low[e] < g.depth[u]:
            if not len(self.pairs):
                raise Error("missing return interval")
            var top = self.pairs[len(self.pairs) - 1]
            var l = top.left.deep
            var r = top.right.deep
            self.link[e] = l if l >= 0 and (r < 0 or g.low[l] > g.low[r]) else r

    def consistent(mut self, g: _Orientation) raises -> Bool:
        var rows = g.ordered(self.side)
        var n = len(rows)
        var cursor = List[Int](length=n, fill=0)
        var stack = List[Int](capacity=n)
        for root in range(n):
            if g.entering[root] >= 0:
                continue
            stack.append(root)
            while len(stack):
                var u = stack[len(stack) - 1]
                var i = cursor[u]
                if i == len(rows[u]):
                    _ = stack.pop()
                    var p = g.entering[u]
                    if p >= 0:
                        self._finish(g, p)
                        if not self._integrate(g, p, cursor[g.tail[p]] == 1):
                            return False
                    continue
                var e = rows[u][i]
                cursor[u] += 1
                self.base[e] = len(self.pairs)
                var v = g.tip[e]
                if g.entering[v] == e:
                    stack.append(v)
                else:
                    self.anchor[e] = e
                    self.pairs.append(
                        _Conflict(_Interval(-1, -1), _Interval(e, e))
                    )
                    if not self._integrate(g, e, i == 0):
                        return False
        return True

    def resolve(mut self) raises:
        # Fold relative signs once per reference, without recursion.
        var path = List[Int](capacity=len(self.link))
        for start in range(len(self.link)):
            var e = start
            while self.link[e] >= 0:
                if len(path) == len(self.link):
                    raise Error("cyclic side constraints")
                path.append(e)
                e = self.link[e]
            while len(path):
                var child = path.pop()
                self.side[child] *= self.side[e]
                self.link[child] = -1
                e = child


struct _Rotation(Movable):
    """Circular doubly linked rows. Here even darts leave the DFS tail."""

    var first: List[Int]
    var prev: List[Int]
    var following: List[Int]

    def __init__(out self, n: Int, m: Int):
        self.first = List[Int](length=n, fill=-1)
        self.prev = List[Int](length=2 * m, fill=-1)
        self.following = List[Int](length=2 * m, fill=-1)

    def _after(mut self, previous: Int, d: Int):
        var successor = self.following[previous]
        self.prev[d] = previous
        self.following[d] = successor
        self.following[previous] = d
        self.prev[successor] = d

    def _append(mut self, u: Int, d: Int):
        var first = self.first[u]
        if first < 0:
            self.first[u] = d
            self.prev[d] = d
            self.following[d] = d
        else:
            self._after(self.prev[first], d)

    def embed(mut self, g: _Orientation, side: List[Int]) -> List[List[Int]]:
        var rows = g.ordered(side)
        var n = len(rows)
        # Incoming tree dart first, followed by ordered outgoing darts.
        for u in range(n):
            if g.entering[u] >= 0:
                self._append(u, 2 * g.entering[u] + 1)
            for e in rows[u]:
                self._append(u, 2 * e)
        var cursor = List[Int](length=n, fill=0)
        var left = List[Int](length=n, fill=-1)
        var right = List[Int](length=n, fill=-1)
        var stack = List[Int](capacity=n)
        for root in range(n):
            if g.entering[root] >= 0:
                continue
            stack.append(root)
            while len(stack):
                var u = stack[len(stack) - 1]
                if cursor[u] == len(rows[u]):
                    _ = stack.pop()
                    continue
                var e = rows[u][cursor[u]]
                cursor[u] += 1
                var v = g.tip[e]
                if g.entering[v] == e:
                    left[u] = 2 * e
                    right[u] = 2 * e
                    stack.append(v)
                elif side[e] > 0:
                    self._after(right[v], 2 * e + 1)
                else:
                    self._after(self.prev[left[v]], 2 * e + 1)
                    left[v] = 2 * e + 1

        # The caller expands edge IDs to original multigraph darts.
        var result = _rows(n)
        for u in range(n):
            var d = self.first[u]
            while d >= 0:
                result[u].append(d // 2)
                d = self.following[d]
                if d == self.first[u]:
                    break
        return result^


def _simple_planar(n: Int, edges: List[UndirectedEdge]) raises -> Bool:
    if n >= 3 and len(edges) > 3 * n - 6:
        return False
    var g = _Orientation(n, edges)
    var sides = _Sides(len(edges))
    return sides.consistent(g)
