"""Duplicate-key groups in an owning, optionally SIMD-probed table."""

from .hash_map import HashMap, _default_hash


struct HashMultiMap[
    K: Copyable & Deinitable & Hashable & Equatable,
    V: Copyable & Deinitable,
    hash_key: def(K) thin -> UInt64 = _default_hash[K],
    probe_width: Int = 1,
](Copyable, Movable, Sized):
    """Own one nonempty list in insertion order per distinct key.

    Stable hashes must agree for equal keys. Probe widths, hashing and
    allocation follow HashMap. Let C be slot capacity, n the number of
    pairs, k distinct keys and d tombstones. A lookup costs expected O(1)
    under uniform hashing and worst O(k+d+1), plus hash/equality costs.
    Copies own independent storage, subject to key and value copy semantics.
    Space is O(C + sum of group capacities). A pop can retain spare capacity.
    """

    comptime _Table = HashMap[
        Self.K, List[Self.V], Self.hash_key, Self.probe_width
    ]

    var _groups: Self._Table
    var _size: Int

    def __init__(out self):
        """Construct an empty multimap without allocating, O(1)."""
        self._groups = Self._Table()
        self._size = 0

    def __len__(self) -> Int:
        """Return the number of pairs including duplicates, O(1)."""
        return self._size

    def distinct(self) -> Int:
        """Return the number of nonempty groups, O(1)."""
        return len(self._groups)

    def __contains__(self, key: Self.K) -> Bool:
        """Borrow key for one lookup. Empty and missing give False."""
        return key in self._groups

    def count(self, key: Self.K) -> Int:
        """Borrow key for one lookup. Return zero if missing or empty."""
        return len(self.values(key))

    def values(
        self, key: Self.K
    ) -> ImmSpan[
        Self.V, origin_of(self._groups._slots[0].entry.value().value[0])
    ]:
        """Borrow values oldest first, empty if absent. One lookup, O(1) space.

        The key is needed only for lookup. End the view before mutating,
        moving or destroying the owner. No values are copied.
        """
        var found, index = self._groups._probe(key)
        if found:
            return self._groups._slots[index].entry.value().value[:]
        return {}

    def insert(mut self, var key: Self.K, var value: Self.V) raises:
        """Consume one pair, retaining the first representative of equal keys.

        Append even identical values. Expected amortized O(1). Worst O(m+1)
        beyond lookup for growing an m-element group. A new group can trigger
        a rehash costing expected O(C+1), worst O(C+k²+1). Total overflow
        and table capacity errors leave the multimap unchanged.
        """
        if self._size == Int.max:
            raise Error("multimap size overflow")
        self._groups.setdefault(key^, List[Self.V]()).append(value^)
        self._size += 1

    def pop(mut self, key: Self.K) -> Optional[Self.V]:
        """Borrow key, moving out its newest value or returning None.

        One lookup plus O(1) moves. Destroy the key if the group empties.
        No shrinking or rehashing. Missing and empty leave self unchanged.
        """
        var found, index = self._groups._probe(key)
        if not found:
            return None
        ref group = self._groups._slots[index].entry.value().value
        var item = group.pop()
        self._size -= 1
        if not group:
            _ = self._groups._take_at(index)
        return Optional[Self.V](item^)

    def pop_all(mut self, key: Self.K) -> List[Self.V]:
        """Move out a whole group in order, or return an empty list.

        Borrow key for one lookup. Drop the stored key on a hit. O(1)
        additional work, including on an empty map. Retain table capacity.
        """
        var found, index = self._groups._probe(key)
        if not found:
            return List[Self.V]()
        var entry = self._groups._take_at(index)
        self._size -= len(entry.value)
        var result = List[Self.V]()
        swap(result, entry.value)
        return result^

    def erase_all(mut self, key: Self.K) -> Int:
        """Destroy a group and return its size, zero if absent or empty.

        Borrow key for one lookup, plus destruction of the key and values.
        """
        return len(self.pop_all(key))

    def keys(self) -> List[Self.K]:
        """Copy the k representatives in unspecified order, empty if k=0.

        O(C+k+1) time plus copy costs. O(k) output space, no mutation.
        """
        return self._groups.keys()

    def clear(mut self):
        """Destroy all n pairs, retaining table capacity. O(C+n+1)."""
        self._groups.clear()
        self._size = 0
