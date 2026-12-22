"""Static Euler tour LCA by preorder minima. See docs/blue1/euler_lca.md."""

from std.collections import ImmSpan
from std.sys import size_of
from .tree_queries import RootedForest
from .sparse_table import SparseTable
from .monoid import IntMin


struct EulerLCA(Copyable, Movable, Sized):
    """Own a forest, first occurrences and a static range-minimum table.

    O(1+n log(n+1)) build, storage and copy. Queries take O(1) time
    and space. No escaped views. Roots have parent -1.
    """

    var _forest: RootedForest
    var _first: List[Int]
    var _rmq: SparseTable[IntMin]

    def __init__(out self, parents: List[Int]) raises:
        """Snapshot live parents as for Span. Empty input is valid."""
        self = Self(Span(parents))

    def __init__(out self, parents: ImmSpan[Int, _]) raises:
        """Snapshot in O(1+n log(n+1)). Reject cycles, bad IDs and oversized input.
        """
        var n = len(parents)
        if (
            n > Int.max // size_of[List[Int]]()
            or n >= Int.max // size_of[Int]() // 2
        ):
            raise Error("Euler forest exceeds storage")
        self._forest = RootedForest(parents)
        self._first = List[Int](length=n, fill=0)
        var tour = _tour(self._forest, self._first)
        self._rmq = SparseTable[IntMin](tour)

    def __len__(self) -> Int:
        """Read the number of vertices in O(1)."""
        return len(self._first)

    def depth(self, v: Int) raises -> Int:
        """Return depth in edges in O(1). Reject invalid IDs."""
        return self._forest.depth(v)

    def lca(self, u: Int, v: Int) raises -> Optional[Int]:
        """Lowest common ancestor or None across components. Invalid IDs raise. O(1).
        """
        if self._forest.root(u) != self._forest.root(v):
            return None
        var a = self._first[u]
        var b = self._first[v]
        var least = self._rmq.query(min(a, b), max(a, b) + 1)
        return self._forest._vertices[least]

    def distance(self, u: Int, v: Int) raises -> Optional[Int]:
        """Count path edges or None across components. Invalid IDs raise. O(1).
        """
        if case .some(w) = self.lca(u, v):
            return self.depth(u) + self.depth(v) - 2 * self.depth(w)
        return None


# Keep the stack walk separate from construction. The pinned optimized
# compiler misbehaved when both loops were in the raising initializer.
@inline(.never)
def _tour(forest: RootedForest, mut first: List[Int]) -> List[Int]:
    var n = len(forest)
    var tour = List[Int](capacity=2 * n)
    var path = List[Int](capacity=n)
    for pos in range(n):
        var v = forest._vertices[pos]
        var depth = forest._depth[v]
        while len(path) > depth:
            _ = path.pop()
            if len(path) > 0:
                tour.append(path[len(path) - 1])
        first[v] = len(tour)
        tour.append(pos)
        path.append(pos)
    while len(path) > 1:
        _ = path.pop()
        tour.append(path[len(path) - 1])
    return tour^
