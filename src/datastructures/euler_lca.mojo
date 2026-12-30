"""Static Euler tour LCA by preorder minima. See docs/blue1/euler_lca.md."""

from std.bit import count_trailing_zeros
from std.collections import ImmSpan
from std.sys import size_of
from .tree_queries import RootedForest
from .sparse_table import SparseTable
from .monoid import IntMin


struct _LinearMinimum(Copyable, Movable, Sized):
    """Static range minima in O(n) build and storage and O(1) queries.

    Split the values into blocks of 64. A sparse table over the block minima
    has n/64 entries on at most 64 levels. Bit j of _stacks[i] is set if
    entry j of i's block is below all later entries of the block up to i.
    """

    comptime _WIDTH = 64
    var _values: List[Int]
    var _stacks: List[UInt64]
    var _blocks: SparseTable[IntMin]

    def __init__(out self, var values: List[Int]) raises:
        self._stacks = _minimum_stacks(values)
        var minima = List[Int](capacity=len(values) // Self._WIDTH + 1)
        for start in range(0, len(values), Self._WIDTH):
            # The bottom of the last stack is the minimum of the block.
            var last = min(start + Self._WIDTH, len(values)) - 1
            minima.append(
                values[start + Int(count_trailing_zeros(self._stacks[last]))]
            )
        self._blocks = SparseTable[IntMin](minima)
        self._values = values^

    def __len__(self) -> Int:
        return len(self._values)

    def _suffix(self, start: Int, last: Int) -> Int:
        # Both positions lie in one block. The lowest stack entry not
        # below start is the minimum of the closed range.
        var skip = start % Self._WIDTH
        var stack = self._stacks[last] >> UInt64(skip)
        return self._values[start + Int(count_trailing_zeros(stack))]

    def query(self, start: Int, last: Int) raises -> Int:
        # Require 0 <= start <= last < len(self).
        var first_block = start // Self._WIDTH
        var last_block = last // Self._WIDTH
        if first_block == last_block:
            return self._suffix(start, last)
        var least = min(
            self._suffix(start, (first_block + 1) * Self._WIDTH - 1),
            self._suffix(last_block * Self._WIDTH, last),
        )
        return min(least, self._blocks.query(first_block + 1, last_block))


def _minimum_stacks(values: List[Int]) -> List[UInt64]:
    # Each entry is pushed once and popped at most once.
    var stacks = List[UInt64](capacity=len(values))
    var open = Array[Int, _LinearMinimum._WIDTH](fill=0)
    var size = 0
    var stack = UInt64(0)
    for i in range(len(values)):
        var offset = i % _LinearMinimum._WIDTH
        if offset == 0:
            size = 0
            stack = 0
        while size and values[i] <= values[i - offset + open[size - 1]]:
            size -= 1
            stack ^= UInt64(1) << UInt64(open[size])
        open[size] = offset
        size += 1
        stack |= UInt64(1) << UInt64(offset)
        stacks.append(stack)
    return stacks^


struct EulerLCA(Copyable, Movable, Sized):
    """Own a forest, first occurrences and a static range-minimum index.

    O(n+1) worst-case build, storage and copy. Queries take O(1) time
    and space. No escaped views. Roots have parent -1.
    """

    var _forest: RootedForest
    var _first: List[Int]
    var _rmq: _LinearMinimum

    def __init__(out self, parents: List[Int]) raises:
        """Snapshot live parents as for Span. Empty input is valid."""
        self = Self(Span(parents))

    def __init__(out self, parents: ImmSpan[Int, _]) raises:
        """Snapshot in O(n+1). Reject cycles, bad IDs and oversized input."""
        var n = len(parents)
        if (
            n > Int.max // size_of[List[Int]]()
            or n >= Int.max // size_of[Int]() // 2
        ):
            raise Error("Euler forest exceeds storage")
        self._forest = RootedForest(parents)
        self._first = List[Int](length=n, fill=0)
        var tour = _tour(self._forest, self._first)
        self._rmq = _LinearMinimum(tour^)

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
        var least = self._rmq.query(min(a, b), max(a, b))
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
