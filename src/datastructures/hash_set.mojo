"""Owning set using exactly the HashMap table logic."""
from .hash_map import HashMap, _default_hash


struct HashSet[
    K: Copyable & Deinitable & Hashable & Equatable,
    hash_key: def(K) thin -> UInt64 = _default_hash[K],
    probe_width: Int = 1,
](Copyable, Movable, Sized):
    """Unique owning keys backed by HashMap[K, Bool, hash_key, probe_width].

    Hash/equality, copy semantics, bounds, loads, and invalidation are identical
    to HashMap. Bool is an internal dummy value, not a second table algorithm.
    No stable addresses or iteration order; no concurrent access support.
    """

    var _map: HashMap[Self.K, Bool, Self.hash_key, Self.probe_width]

    def __init__(out self):
        """Construct a lazy empty set in O(1)."""
        self._map = HashMap[Self.K, Bool, Self.hash_key, Self.probe_width]()

    def __len__(self) -> Int:
        """Return unique key count in O(1)."""
        return len(self._map)

    def capacity(self) -> Int:
        """Return slot count in O(1)."""
        return self._map.capacity()

    def tombstones(self) -> Int:
        """Return deleted slot count in O(1)."""
        return self._map.tombstones()

    def insert(mut self, var key: Self.K) raises -> Bool:
        """Consume key; True if new, False if duplicate (original key retained).

        Duplicate input is destroyed. Expected amortized O(1); bounds and
        capacity failure behavior match HashMap.insert.
        """
        return self._map.insert(key^, True)

    def contains(self, key: Self.K) -> Bool:
        """Borrow key; expected O(1) membership, worst O(n+d+1); empty False."""
        return self._map.contains(key)

    def __contains__(self, key: Self.K) -> Bool:
        """Membership operator; same contract as contains."""
        return self.contains(key)

    def search(self, key: Self.K) -> Bool:
        """Test membership. Textbook name for contains."""
        return self.contains(key)

    def get(self, key: Self.K) -> Optional[Self.K]:
        """Return a copy of the retained key, or None if missing/empty.

        Expected O(1), worst O(n+d+1), plus copy cost. No mutation.
        """
        var found, index = self._map._probe(key)
        if found:
            return Optional[Self.K](
                self._map._slots[index].entry.value().key.copy()
            )
        return None

    def remove(mut self, key: Self.K) -> Bool:
        """Destroy key if present; True if removed, False if empty/missing.

        Borrow input; keep tombstone. Expected O(1), worst O(n+d+1).
        """
        return self._map.remove(key)

    def delete(mut self, key: Self.K) -> Bool:
        """Destroy a key if present. Textbook name for remove."""
        return self.remove(key)

    def clear(mut self):
        """Destroy all keys/tombstones; retain capacity, O(C+1)."""
        self._map.clear()

    def reserve(mut self, count: Int) raises:
        """Reserve total live count; same checks and bounds as HashMap.reserve.
        """
        self._map.reserve(count)

    def keys(self) -> List[Self.K]:
        """Independent owned snapshot, unspecified order; O(C+n) plus copying.

        Empty returns empty. Generated set copy costs O(C) plus key copies;
        copies and snapshots remain valid after any source mutation/destruction.
        """
        return self._map.keys()
