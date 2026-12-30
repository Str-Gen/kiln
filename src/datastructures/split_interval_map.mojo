"""Checked split integer sums. See docs/blue1/split_interval_map.md."""
from .interval_map import IntervalMap, IntIntervalSum, IntervalMapEntry
from .interval_set import _check_interval


struct SplitIntervalMap(Copyable, Movable, Sized):
    """Keep distinct live pieces even when neighboring values agree."""

    var _map: IntervalMap[Int, IntIntervalSum, False]

    def __init__(out self):
        self._map = IntervalMap[Int, IntIntervalSum, False]()

    def __len__(self) -> Int:
        return len(self._map)

    def get(self, x: Int) -> Int:
        return self._map.get(x)

    def segments(self) -> List[IntervalMapEntry[Int, Int]]:
        return self._map.segments()

    def erase(mut self, low: Int, high: Int) raises:
        self._map.erase(low, high)

    def add(mut self, low: Int, high: Int, delta: Int) raises:
        """Preflight every affected sum before building the replacement."""
        _check_interval(low, high)
        if low == high or not delta:
            return
        ref tree = self._map._segments
        var link = tree.seek(low)
        while link:
            ref s = tree.at(link)
            if s.low >= high:
                break
            if (delta > 0 and s.value > Int.max - delta) or (
                delta < 0 and s.value < Int.min - delta
            ):
                raise Error("interval sum overflow")
            link = tree.next(link)
        self._map.add(low, high, delta)
