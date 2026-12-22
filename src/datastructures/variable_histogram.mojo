"""Variable-width bins. See docs/blue1/variable_histogram.md."""
from std.math import isfinite
from std.sys import size_of
from .histogram import _add_count


struct VariableHistogram(Copyable, Movable, Sized):
    """Fixed sorted edges with explicit flow counts."""

    var _edges: List[Float64]
    var _counts: List[UInt64]

    def __init__(out self, edges: List[Float64]) raises:
        if len(edges) < 2 or len(edges) >= Int.max // size_of[UInt64]():
            raise Error("invalid edge count")
        for i in range(len(edges)):
            if not isfinite(edges[i]) or (i and edges[i] <= edges[i - 1]):
                raise Error("edges must be finite and increasing")
        self._edges = edges.copy()
        self._counts = List[UInt64](length=len(edges) + 1, fill=0)

    def __len__(self) -> Int:
        return len(self._edges) - 1

    def index(self, x: Float64) -> Int:
        var lo = 0
        var hi = len(self._edges)
        while lo < hi:
            var mid = lo + (hi - lo) // 2
            if x < self._edges[mid]:
                hi = mid
            else:
                lo = mid + 1
        return lo - 1

    def fill(mut self, x: Float64, count: UInt64 = 1) raises:
        var i = self.index(x)
        _add_count(self._counts, i + 1, count)

    def __getitem__(self, i: Int) raises -> UInt64:
        if i < 0 or i >= len(self):
            raise Error("invalid bin")
        return self._counts[i + 1]

    def underflow(self) -> UInt64:
        return self._counts[0]

    def overflow(self) -> UInt64:
        return self._counts[len(self) + 1]
