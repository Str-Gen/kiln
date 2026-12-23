"""Sorted duplicate keys. See docs/blue1/flat_multimap.md."""
from .bounds import _bound_index
from .flat_map import _map_before
from .ordered_map import MapEntry


struct FlatMultiMap[
    K: Copyable & Deinitable & Comparable, V: Copyable & Deinitable
](Copyable, Movable, Sized):
    """Stable equivalent keys under a strict weak ordering."""

    var _entries: List[MapEntry[Self.K, Self.V]]

    def __init__(out self):
        self._entries = List[MapEntry[Self.K, Self.V]]()

    def __len__(self) -> Int:
        return len(self._entries)

    def __getitem__(self, i: Int) raises -> MapEntry[Self.K, Self.V]:
        if i < 0 or i >= len(self):
            raise Error("rank out of range")
        return self._entries[i].copy()

    def lower_rank(self, key: Self.K) -> Int:
        return _bound_index(
            self._entries, key, _map_before[Self.K, Self.V, False]
        )

    def upper_rank(self, key: Self.K) -> Int:
        return _bound_index(
            self._entries, key, _map_before[Self.K, Self.V, True]
        )

    def insert(mut self, var key: Self.K, var value: Self.V):
        """Own both arguments and append within the equivalence class."""
        var i = self.upper_rank(key)
        self._entries.insert(i, MapEntry[Self.K, Self.V](key^, value^))

    def erase(mut self, first: Int, last: Int) raises:
        """Erase [first,last) with one forward pass over the suffix."""
        if first < 0 or last < first or last > len(self):
            raise Error("invalid rank range")
        if first == last:
            return
        var width = last - first
        for i in range(last, len(self)):
            self._entries.swap_elements(i - width, i)
        for _ in range(width):
            _ = self._entries.pop()
