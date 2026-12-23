"""Static rerooted subtree sums. See docs/blue1/rerooted_sums.md."""

from std.sys import size_of
from .tree_queries import RootedForest

comptime _W = SIMD[DType.int128, 1]


struct RerootedSums(Copyable, Movable, Sized):
    """Own a validated forest and a prefix sum over heavy-first preorder.

    O(n+1) construction, storage and independent copy. No borrowed views.
    """

    var _forest: RootedForest
    var _prefix: List[_W]

    def __init__(out self, parents: List[Int], values: List[Int]) raises:
        """Snapshot one value per vertex, including empty input.

        Require -1 roots and acyclic in-range parents. Reject oversized buffers.
        """
        var n = len(parents)
        if (
            n != len(values)
            or n > Int.max // size_of[List[Int]]()
            or n >= Int.max // size_of[_W]()
        ):
            raise Error("invalid rerooted sum dimensions")
        self._forest = RootedForest(parents)
        self._prefix = List[_W](capacity=n + 1)
        self._prefix.append(0)
        var total = _W(0)
        for v in self._forest._vertices:
            total += _W(values[v])
            self._prefix.append(total)

    def __len__(self) -> Int:
        """Return the vertex count in O(1)."""
        return len(self._forest)

    def _range(self, a: Int, b: Int) -> _W:
        return self._prefix[b] - self._prefix[a]

    def query(self, vertex: Int, root: Int) raises -> _W:
        """Exact inclusive subtree sum after rerooting at root.

        Raise for invalid or disconnected vertices. O(1+log(n+1)) worst
        time and O(1) scratch. No mutation.
        """
        ref f = self._forest
        var component = f.root(vertex)
        if component != f.root(root):
            raise Error("disconnected rerooting")
        var (start, end) = f.subtree_range(component)
        if root == vertex:
            return self._range(start, end)
        var (a, b) = f.subtree_range(vertex)
        var p = f._position[root]
        if p < a or p >= b:
            return self._range(a, b)
        # Find the child of vertex on its path to root.
        var v = root
        while f._head[v] != f._head[vertex]:
            var h = f._head[v]
            if f._parents[h] == vertex:
                v = h
                break
            v = f._parents[h]
        if f._head[v] == f._head[vertex]:
            v = f._vertices[a + 1]
        var (l, r) = f.subtree_range(v)
        return self._range(start, l) + self._range(r, end)
