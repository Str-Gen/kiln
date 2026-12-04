"""Sorted owning flat map. See docs/flat-containers.md."""

from .flat_set import _flat_bound
from .ordered_map import MapEntry


def _map_before[
    K: Copyable & Deinitable & Comparable, V: Copyable & Deinitable, upper: Bool
](entry: MapEntry[K, V], key: K) -> Bool:
    comptime if upper:
        return not (key < entry.key)
    return entry.key < key


struct FlatMap[K: Copyable & Deinitable & Comparable, V: Copyable & Deinitable](
    Copyable, Movable, Sized
):
    """Own sorted entries, unique under strict-weak-order equivalence of K's `<`.

    `<` must be pure and define a strict weak ordering; `==` is not used.
    No default value construction is required. Snapshot queries copy results,
    and mutations preserve snapshots. Element copy semantics
    determine payload independence. O(C+1) storage for retained List capacity C;
    copy O(C+n+1), move O(1), destruction O(n+1). Bounds assume constant-cost
    element operations and exclude allocator costs.
    """

    var _entries: List[MapEntry[Self.K, Self.V]]

    def __init__(out self):
        """Create an empty map in O(1)."""
        self._entries = List[MapEntry[Self.K, Self.V]]()

    def __len__(self) -> Int:
        """Return the live entry count in O(1), zero if empty."""
        return len(self._entries)

    def _bound[upper: Bool](self, key: Self.K) -> Int:
        return _flat_bound[_map_before[Self.K, Self.V, upper]](
            self._entries, key
        )

    def _find(self, key: Self.K) -> Int:
        var i = self._bound[False](key)
        if i < len(self) and not (key < self._entries[i].key):
            return i
        return len(self)

    def __contains__(self, key: Self.K) -> Bool:
        """Equivalent-key membership, O(log(n+1)); False if absent/empty."""
        return self._find(key) < len(self)

    def insert_or_assign(mut self, var key: Self.K, var value: Self.V) -> Bool:
        """Consume key/value; True if new, False if replaced; empty inserts.

        Replacement preserves the original key and destroys the previous value.
        O(log(n+1)) comparisons; insertion adds O(n+1) worst-case moves including
        growth. Replacement only searches and assigns. Snapshots stay valid.
        """
        var i = self._bound[False](key)
        if i < len(self) and not (key < self._entries[i].key):
            self._entries[i].value = value^
            return False
        self._entries.insert(i, MapEntry[Self.K, Self.V](key^, value^))
        return True

    def get(self, key: Self.K) -> Optional[Self.V]:
        """Copy value, O(log(n+1)); None if absent/empty."""
        var i = self._find(key)
        if i == len(self):
            return None
        return Optional[Self.V](self._entries[i].value.copy())

    def __getitem__(self, key: Self.K) raises -> Self.V:
        """Copy value, O(log(n+1)); raise Error if absent/empty without mutation.
        """
        return self.borrow_value(key).copy()

    def borrow_value(
        ref self, key: Self.K
    ) raises -> ref[self._entries[0].value] Self.V:
        """Borrow a mapped value in O(log(n+1)); raise if absent or empty.

        A mutable map permits value mutation through the result. The key
        is only used for lookup. End the borrow before structurally mutating,
        moving, or destroying the map.
        """
        var i = self._find(key)
        if i == len(self):
            raise Error("flat map key not found")
        return self._entries[i].value

    def remove(mut self, key: Self.K) -> Bool:
        """Destroy equivalent entry; False if absent/empty, True if removed.

        O(log(n+1)) comparisons and O(n) worst-case shifts; retain capacity.
        """
        var i = self._find(key)
        if i == len(self):
            return False
        _ = self._entries.pop(i)
        return True

    def lower_bound(self, key: Self.K) -> Optional[MapEntry[Self.K, Self.V]]:
        """Copy first entry with key >= query in ordering, O(log(n+1)).

        Return None at end or when empty.
        """
        var i = self._bound[False](key)
        if i == len(self):
            return None
        return Optional[MapEntry[Self.K, Self.V]](self._entries[i].copy())

    def upper_bound(self, key: Self.K) -> Optional[MapEntry[Self.K, Self.V]]:
        """Copy first entry with key > query in ordering, O(log(n+1)).

        Return None at end or when empty.
        """
        var i = self._bound[True](key)
        if i == len(self):
            return None
        return Optional[MapEntry[Self.K, Self.V]](self._entries[i].copy())

    def entries_view(
        self,
    ) -> Span[MapEntry[Self.K, Self.V], origin_of(self._entries[0])]:
        """Borrow all sorted entries in O(1), or an empty span when empty.

        The read-only view allocates nothing. End its use before mutating,
        moving, or destroying the map.
        """
        return self._entries[:]

    def entries(self) -> List[MapEntry[Self.K, Self.V]]:
        """Copy sorted entries, O(n+1) time/output space; empty list if empty.
        """
        var result = List[MapEntry[Self.K, Self.V]](capacity=len(self))
        for entry in self._entries:
            result.append(entry.copy())
        return result^

    def clear(mut self):
        """Destroy all entries in O(n+1), retain capacity; empty is a no-op."""
        self._entries.clear()
