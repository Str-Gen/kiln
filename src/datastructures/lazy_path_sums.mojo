"""Heavy-light path additions with exact sums. See docs/blue1/lazy_path_sums.md."""

from std.sys import size_of
from .tree_queries import HeavyLightDecomposition, _path_trees

comptime _W = SIMD[DType.int128, 1]


@fieldwise_init
struct _Span(Copyable, Movable):
    # One node of the search tree of a heavy path. An addition to a prefix
    # of a subtree ending here stays in added.
    var parent: Int
    # Positions of this subtree up to and including this one.
    var width: Int
    # Sum of those positions, without additions held here or above.
    var low: _W
    # Pending amount for each of those positions.
    var added: _W


struct LazyPathSums(Copyable, Movable, Sized):
    """Fixed forest with inclusive vertex path edits and signed 128-bit sums.

    O(n+1) storage, construction and independent copy. No borrowed views.
    Queries do not change the structure.
    """

    var _hld: HeavyLightDecomposition
    var _values: List[Int]
    var _spans: List[_Span]
    var _room: _W

    def __init__(out self, parents: List[Int], values: List[Int]) raises:
        """Snapshot equal length Lists, including empty. Reject cycles,
        invalid parents (roots use -1) and unrepresentable buffers.
        """
        var n = len(parents)
        if (
            n != len(values)
            or n > Int.max // size_of[List[Int]]()
            or n > Int.max // size_of[_Span]()
        ):
            raise Error("invalid path sum dimensions")
        self._hld = HeavyLightDecomposition(parents)
        self._values = List[Int](capacity=n)
        self._spans = List[_Span](capacity=n)
        # Each update affects any one vertex at most once.
        self._room = _W.max // _W(max(n, 1)) + _W(Int.min)
        # Mojo 1.3.0 frees locals too early in nested loops that run before
        # every field is set, so set them all first.
        var sums = List[_W](capacity=n + 1)
        sums.append(0)
        var links = _path_trees(self._hld._forest)
        for i in range(n):
            var value = values[self._hld._forest._vertices[i]]
            self._values.append(value)
            sums.append(sums[i] + _W(value))
            # The left subtree lies at smaller positions and is complete.
            var width = 1
            var left = links[i].left
            while left != -1:
                width += self._spans[left].width
                left = links[left].right
            self._spans.append(
                _Span(
                    links[i].parent, width, sums[i + 1] - sums[i + 1 - width], 0
                )
            )

    def __len__(self) -> Int:
        """Vertex count in O(1)."""
        return len(self._values)

    def remaining_magnitude(self) -> _W:
        """O(1) remaining budget for the sum of absolute update amounts."""
        return self._room

    def _add_prefix(mut self, last: Int, amount: _W):
        # Add to the heavy path of last, from its head through last.
        var count = 0
        var i = last
        while i != -1:
            ref span = self._spans[i]
            if i <= last:
                # Everything here up to i is in the prefix.
                span.added += amount
                count += span.width
            else:
                span.low += amount * _W(count)
            i = span.parent

    def _sum_prefix(self, last: Int) -> _W:
        var total = _W(0)
        var count = 0
        var i = last
        while i != -1:
            ref span = self._spans[i]
            if i <= last:
                total += span.low + span.added * _W(span.width)
                count += span.width
            else:
                total += span.added * _W(count)
            i = span.parent
        return total

    def add(mut self, u: Int, v: Int, amount: Int) raises:
        """Add to all vertices from u to v. O(log(n+1)) worst case.

        Invalid IDs, disconnection and budget exhaustion raise before mutation.
        """
        var path = self._hld.path_ranges(u, v)
        var x = _W(amount)
        var cost = max(x, -x)
        if cost > self._room:
            raise Error("path addition budget exceeded")
        for part in path:
            self._add_prefix(part.end - 1, x)
            if not self._is_head(part.start):
                self._add_prefix(part.start - 1, -x)
        self._room -= cost

    def query(self, u: Int, v: Int) raises -> _W:
        """Sum from u to v in O(log(n+1)) worst case. Invalid IDs or
        disconnection raise.
        """
        var path = self._hld.path_ranges(u, v)
        var total = _W(0)
        for part in path:
            total += self._sum_prefix(part.end - 1)
            if not self._is_head(part.start):
                total -= self._sum_prefix(part.start - 1)
        return total

    def _is_head(self, position: Int) -> Bool:
        ref forest = self._hld._forest
        var v = forest._vertices[position]
        return forest._head[v] == v

    def get(self, u: Int) raises -> _W:
        """Read one value in O(log(n+1)). Invalid ID raises."""
        var start = self._hld.position(u)
        var total = _W(self._values[start])
        var i = start
        while i != -1:
            ref span = self._spans[i]
            if i >= start:
                total += span.added
            i = span.parent
        return total
