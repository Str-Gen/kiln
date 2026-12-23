"""Heavy-light path additions with exact sums. See docs/blue1/lazy_path_sums.md."""

from std.sys import size_of
from .tree_queries import HeavyLightDecomposition
from .lazy_segment_tree import LazyAction, LazySegmentTree

comptime _W = SIMD[DType.int128, 1]


struct _AddSum(LazyAction):
    comptime Value = _W
    comptime Update = _W

    @staticmethod
    def identity() -> _W:
        return 0

    @staticmethod
    def combine(left: _W, right: _W) -> _W:
        return left + right

    @staticmethod
    def identity_update() -> _W:
        return 0

    @staticmethod
    def compose(newer: _W, older: _W) -> _W:
        return newer + older

    @staticmethod
    def apply(update: _W, value: _W, length: Int) -> _W:
        return value + update * _W(length)


struct LazyPathSums(Copyable, Movable, Sized):
    """Fixed forest with inclusive vertex path edits and signed 128-bit sums.

    O(n+1) storage, construction and independent copy. No borrowed views.
    Queries can push pending updates without changing logical values.
    """

    var _hld: HeavyLightDecomposition
    var _tree: LazySegmentTree[_AddSum]
    var _room: _W

    def __init__(out self, parents: List[Int], values: List[Int]) raises:
        """Snapshot equal length Lists, including empty. Reject cycles,
        invalid parents (roots use -1) and unrepresentable buffers.
        """
        var n = len(parents)
        if (
            n != len(values)
            or n > Int.max // size_of[List[Int]]()
            or n > Int.max // size_of[_W]()
        ):
            raise Error("invalid path sum dimensions")
        self._hld = HeavyLightDecomposition(parents)
        var ordered = List[_W](capacity=n)
        for v in self._hld._forest._vertices:
            ordered.append(_W(values[v]))
        self._tree = LazySegmentTree[_AddSum](ordered)
        # Each update affects any one vertex at most once.
        self._room = _W.max // _W(max(n, 1)) + _W(Int.min)

    def __len__(self) -> Int:
        """Vertex count in O(1)."""
        return len(self._tree)

    def remaining_magnitude(self) -> _W:
        """O(1) remaining budget for the sum of absolute update amounts."""
        return self._room

    def add(mut self, u: Int, v: Int, amount: Int) raises:
        """Add to all vertices from u to v. O(log²(n+1)) worst case.

        Invalid IDs, disconnection and budget exhaustion raise before mutation.
        """
        var path = self._hld.path_ranges(u, v)
        var x = _W(amount)
        var cost = max(x, -x)
        if cost > self._room:
            raise Error("path addition budget exceeded")
        for part in path:
            self._tree.update(part.start, part.end, x)
        self._room -= cost

    def query(mut self, u: Int, v: Int) raises -> _W:
        """Sum from u to v in O(log²(n+1)). Invalid IDs or disconnection raise.
        """
        var path = self._hld.path_ranges(u, v)
        var total = _W(0)
        for part in path:
            total += self._tree.query(part.start, part.end)
        return total

    def get(mut self, u: Int) raises -> _W:
        """Read one value in O(log(n+1)). Invalid ID raises."""
        return self._tree.get(self._hld.position(u))
