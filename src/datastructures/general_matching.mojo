"""Maximum-cardinality matching by blossom contraction.

See docs/blue1/general_matching.md for the proof and bounds.
"""
from .undirected_components import UndirectedEdge, _incidence


comptime _UNSEEN = UInt8(0)
comptime _INNER = UInt8(1)
comptime _OUTER = UInt8(2)
comptime _REMOVED = UInt8(3)


struct _Forest(Movable):
    """One alternating tree at a time over a persistent matching.

    Outer vertices have an even alternating path to the root. Disjoint sets
    hold the contracted blossoms, each labeled by its base. An inner vertex
    absorbed by a blossom stores the edge that closed it, near end first.
    """

    var mate: List[Int]
    var parent: List[Int]
    var state: List[UInt8]
    var near: List[Int]
    var far: List[Int]
    var set_parent: List[Int]
    var set_size: List[Int]
    var set_base: List[Int]
    var mark: List[Int]
    var stamp: Int
    var touched: List[Int]
    var queue: List[Int]

    def __init__(out self, n: Int):
        self.mate = List[Int](length=n, fill=-1)
        self.parent = List[Int](length=n, fill=-1)
        self.state = List[UInt8](length=n, fill=_UNSEEN)
        self.near = List[Int](length=n, fill=-1)
        self.far = List[Int](length=n, fill=-1)
        self.set_parent = List[Int](capacity=n)
        for v in range(n):
            self.set_parent.append(v)
        self.set_size = List[Int](length=n, fill=1)
        self.set_base = self.set_parent.copy()
        self.mark = List[Int](length=n, fill=0)
        self.stamp = 0
        self.touched = List[Int]()
        self.queue = List[Int]()

    def find(mut self, var v: Int) -> Int:
        while self.set_parent[v] != v:
            self.set_parent[v] = self.set_parent[self.set_parent[v]]
            v = self.set_parent[v]
        return v

    def base(mut self, v: Int) -> Int:
        return self.set_base[self.find(v)]

    def join(mut self, v: Int, base: Int):
        """Merge the sets of v and base, keeping base as the label."""
        var a = self.find(v)
        var b = self.find(base)
        if self.set_size[a] > self.set_size[b]:
            swap(a, b)
        self.set_parent[a] = b
        self.set_size[b] += self.set_size[a]
        self.set_base[b] = base

    def add_outer(mut self, v: Int):
        self.state[v] = _OUTER
        self.touched.append(v)
        self.queue.append(v)

    def above(mut self, base: Int) -> Int:
        """The next base toward the root, or -1 at the root."""
        if self.mate[base] < 0:
            return -1
        return self.base(self.parent[self.mate[base]])

    def common(mut self, var a: Int, var b: Int) -> Int:
        """Lowest common ancestor of two bases.

        Alternate between the paths, so the cost is linear in the cycle.
        """
        self.stamp += 1
        while True:
            if a >= 0:
                if self.mark[a] == self.stamp:
                    return a
                self.mark[a] = self.stamp
                a = self.above(a)
            swap(a, b)

    def absorb(mut self, near: Int, far: Int, base: Int):
        """Contract the path from near to base. Its inner vertices become
        outer by going around through the edge (near, far)."""
        var b = self.base(near)
        while b != base:
            var inner = self.mate[b]
            var next = self.base(self.parent[inner])
            self.near[inner] = near
            self.far[inner] = far
            self.state[inner] = _OUTER
            self.queue.append(inner)
            self.join(b, base)
            self.join(inner, base)
            b = next

    def augment(mut self, exposed: Int, outer: Int, root: Int):
        """Match exposed to outer and flip the path from outer to root."""
        var pairs: List[Tuple[Int, Int]] = [(exposed, outer)]
        # Each entry is an even alternating path still to be expanded.
        var paths: List[Tuple[Int, Int]] = [(outer, root)]
        while paths:
            var v, end = paths.pop()
            while v != end:
                var w = self.mate[v]
                if self.near[v] < 0:
                    pairs.append((w, self.parent[w]))
                    v = self.parent[w]
                else:
                    paths.append((self.near[v], w))
                    pairs.append((self.near[v], self.far[v]))
                    v = self.far[v]
        for pair in pairs:
            self.mate[pair[0]] = pair[1]
            self.mate[pair[1]] = pair[0]

    def grow(
        mut self,
        root: Int,
        edges: List[UndirectedEdge],
        rows: List[List[Int]],
    ) -> Bool:
        """Search from an exposed root and augment if possible. O(E a(V))."""
        self.queue.clear()
        self.add_outer(root)
        var head = 0
        while head < len(self.queue):
            var u = self.queue[head]
            head += 1
            for i in rows[u]:
                var v = edges[i]._other(u)
                if self.state[v] == _UNSEEN:
                    if self.mate[v] < 0:
                        self.augment(v, u, root)
                        return True
                    self.parent[v] = u
                    self.state[v] = _INNER
                    self.touched.append(v)
                    self.add_outer(self.mate[v])
                elif self.state[v] == _OUTER:
                    var a = self.base(u)
                    var b = self.base(v)
                    if a != b:
                        var base = self.common(a, b)
                        self.absorb(u, v, base)
                        self.absorb(v, u, base)
        return False

    def finish(mut self, augmented: Bool):
        """Reset the tree, or remove it for good if it cannot augment."""
        for v in self.touched:
            if augmented:
                self.state[v] = _UNSEEN
                self.near[v] = -1
                self.set_parent[v] = v
                self.set_size[v] = 1
                self.set_base[v] = v
            else:
                self.state[v] = _REMOVED
        self.touched.clear()

    def take_mate(deinit self) -> List[Int]:
        return self.mate^


def general_matching(n: Int, edges: List[UndirectedEdge]) raises -> List[Int]:
    """Return the partner of each vertex in a maximum matching, or -1.

    Borrow an undirected multigraph on [0,n). Loops and parallel edges are
    allowed. Invalid sizes or endpoints raise. Any maximum matching may be
    returned, deterministically. O(1+V+VE a(V)) worst-case time for the
    inverse Ackermann function a, O(1+V+E) space.
    """
    var rows = _incidence(n, edges)
    var forest = _Forest(n)
    for root in range(n):
        if forest.mate[root] < 0:
            forest.finish(forest.grow(root, edges, rows))
    return forest^.take_mate()
