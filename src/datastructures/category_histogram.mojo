"""Fixed categorical counts. See docs/blue1/category_histogram.md."""
from .histogram import _add_count
from std.sys import size_of


struct CategoryHistogram[K: Copyable & Deinitable & Equatable](
    Copyable, Movable, Sized
):
    var _labels: List[Self.K]
    var _counts: List[UInt64]

    def __init__(out self, labels: List[Self.K]) raises:
        if len(labels) >= Int.max // size_of[UInt64]():
            raise Error("too many labels")
        for i in range(len(labels)):
            for j in range(i):
                if labels[i] == labels[j]:
                    raise Error("duplicate label")
        self._labels = List[Self.K](
            length=len(labels), fill_with=lambda i: labels[i].copy()
        )
        self._counts = List[UInt64](length=len(labels) + 1, fill=0)

    def __len__(self) -> Int:
        return len(self._labels)

    def index(self, x: Self.K) -> Int:
        for i in range(len(self)):
            if self._labels[i] == x:
                return i
        return len(self)

    def __getitem__(self, i: Int) raises -> UInt64:
        if i < 0 or i >= len(self):
            raise Error("invalid bin")
        return self._counts[i]

    def unknown(self) -> UInt64:
        return self._counts[len(self)]

    def fill(mut self, x: Self.K, count: UInt64 = 1) raises:
        var i = self.index(x)
        _add_count(self._counts, i, count)

    def merge(mut self, other: Self) raises:
        if self._labels != other._labels:
            raise Error("different categories")
        for i in range(len(self) + 1):
            if other._counts[i] > UInt64.max - self._counts[i]:
                raise Error("count overflow")
        for i in range(len(self) + 1):
            self._counts[i] += other._counts[i]
