"""Insertion-stable duplicate ranks. See docs/blue1/ranked_multimap.md."""

from .ordered_map import MapEntry
from .order_statistic_tree import OrderStatisticTree


@fieldwise_init
struct _Ranked[K: Comparable & Copyable & Deinitable, V: Copyable & Deinitable](
    Comparable, Copyable, Movable
):
    var row: MapEntry[Self.K, Self.V]
    var ticket: UInt64

    def __lt__(self, other: Self) -> Bool:
        if self.row.key < other.row.key:
            return True
        if other.row.key < self.row.key:
            return False
        return self.ticket < other.ticket

    def __eq__(self, other: Self) -> Bool:
        return self.ticket == other.ticket and not (
            self.row.key < other.row.key or other.row.key < self.row.key
        )

    def take_row(deinit self) -> MapEntry[Self.K, Self.V]:
        return self.row^


def _before[
    K: Comparable & Copyable & Deinitable, V: Copyable & Deinitable, upper: Bool
](item: _Ranked[K, V], key: K) -> Bool:
    comptime if upper:
        return not (key < item.row.key)
    return item.row.key < key


struct RankedMultiMap[
    K: Comparable & Copyable & Deinitable, V: Copyable & Deinitable
](Copyable, Movable, Sized):
    """Own rows in ascending key order, preserving insertion order within ties.
    """

    comptime Row = MapEntry[Self.K, Self.V]
    comptime Item = _Ranked[Self.K, Self.V]
    var _tree: OrderStatisticTree[Self.Item]
    var _next: UInt64

    def __init__(out self):
        """Start empty in O(1)."""
        self._tree = OrderStatisticTree[Self.Item]()
        self._next = 0

    def __len__(self) -> Int:
        """Return the number of rows, including duplicates, in O(1)."""
        return len(self._tree)

    def rank(self, key: Self.K) -> Int:
        """Count smaller keys in O(log(n+2)), zero on empty."""
        return self._tree._rank_by[_before[Self.K, Self.V, False]](key)

    def upper_rank(self, key: Self.K) -> Int:
        """Count smaller and equivalent keys in O(log(n+2))."""
        return self._tree._rank_by[_before[Self.K, Self.V, True]](key)

    def count(self, key: Self.K) -> Int:
        """Count equivalent keys, zero if absent, in O(log(n+2))."""
        return self.upper_rank(key) - self.rank(key)

    def range_count(self, lo: Self.K, hi: Self.K) raises -> Int:
        """Count keys in [lo, hi) in O(log(n+2)). Reject reversed bounds."""
        if hi < lo:
            raise Error("reversed key interval")
        return self.rank(hi) - self.rank(lo)

    def insert(mut self, var key: Self.K, var value: Self.V) raises -> Int:
        """Consume and insert after ties. Return the new row's rank in O(log(n+2)).
        """
        if not len(self):
            self._next = 0
        if self._next == UInt64.max or len(self) == Int.max:
            raise Error("ranked multimap capacity exhausted")
        var index = self.upper_rank(key)
        _ = self._tree.insert(Self.Item(Self.Row(key^, value^), self._next))
        self._next += 1
        return index

    def select(self, index: Int) raises -> Self.Row:
        """Copy the row at zero-based index. Invalid ranks raise. O(log(n+2)).
        """
        return self._tree.select(index).take_row()

    def erase(mut self, index: Int) raises -> Self.Row:
        """Copy and remove a row in O(log(n+2)). Invalid ranks raise unchanged.
        """
        var selected = self._tree.select(index)
        _ = self._tree.remove(selected)
        return selected^.take_row()
