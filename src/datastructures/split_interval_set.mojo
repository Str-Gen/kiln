"""Preserve boundaries in interval union. See docs/blue1/split_interval_set.md."""
from .interval_map import IntervalMap, IntIntervalSum
from .interval_set import IntervalRange


struct SplitIntervalSet(Copyable, Movable, Sized):
    """Retain live boundaries by assigning one without joining neighbors."""

    var _map: IntervalMap[Int, IntIntervalSum, False]

    def __init__(out self):
        self._map = IntervalMap[Int, IntIntervalSum, False]()

    def __len__(self) -> Int:
        return len(self._map)

    def add(mut self, low: Int, high: Int) raises:
        self._map.assign(low, high, 1)

    def remove(mut self, low: Int, high: Int) raises:
        self._map.erase(low, high)

    def contains(self, point: Int) -> Bool:
        return self._map.contains(point)

    def segments(self) -> List[IntervalRange[Int]]:
        var out_ranges = List[IntervalRange[Int]](capacity=len(self))
        ref tree = self._map._segments
        var link = tree.first()
        while link:
            ref item = tree.at(link)
            out_ranges.append(IntervalRange[Int](item.low, item.high))
            link = tree.next(link)
        return out_ranges^
