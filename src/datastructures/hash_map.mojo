"""Owning scalar linear-probing containers; see docs/scalar-hash-containers.md."""
from std.sys import size_of


def _default_hash[K: Hashable](key: K) -> UInt64:
    return hash(key)


@fieldwise_init
struct HashEntry[K: Copyable & Deinitable, V: Copyable & Deinitable](
    Copyable, Movable
):
    """An owned snapshot entry. Mutating it never mutates its source table."""

    var key: Self.K
    var value: Self.V


struct _Slot[K: Copyable & Deinitable, V: Copyable & Deinitable](
    Copyable, Movable
):
    var entry: Optional[HashEntry[Self.K, Self.V]]
    var used: Bool

    def __init__(out self):
        self.entry = None
        self.used = False


struct HashMap[
    K: Copyable & Deinitable & Hashable & Equatable,
    V: Copyable & Deinitable,
    hash_key: def(K) thin -> UInt64 = _default_hash[K],
](Copyable, Movable, Sized):
    """Own unique keys and values; equality must imply identical stable hashes.

    Linear probing, live load <= 1/2, occupied load <= 3/4. Snapshot independence
    follows element copy semantics. A value borrow depends on the map's storage.
    Expected O(1) search/removal and amortized insertion under well-distributed
    hashing; probes are worst-case O(n+d+1), with n live and d deleted slots.
    Capacity scans cost O(C); rehash can cost O(C+n²) with adversarial hashes.
    All operation bounds exclude nonconstant element/hash/equality costs.
    """

    var _slots: List[_Slot[Self.K, Self.V]]
    var _size: Int
    var _occupied: Int

    def __init__(out self):
        """Construct a lazy empty map in O(1)."""
        self._slots = List[_Slot[Self.K, Self.V]]()
        self._size = 0
        self._occupied = 0

    def __len__(self) -> Int:
        """Return the live entry count in O(1)."""
        return self._size

    def capacity(self) -> Int:
        """Return physical slot count in O(1), zero before first allocation."""
        return len(self._slots)

    def tombstones(self) -> Int:
        """Return deleted slot count in O(1); occupied = len + tombstones."""
        return self._occupied - self._size

    def _probe(self, key: Self.K) -> Tuple[Bool, Int]:
        var cap = self.capacity()
        if cap == 0:
            return False, -1
        var index = Int(Self.hash_key(key) & UInt64(cap - 1))
        var deleted = -1
        for _ in range(cap):
            if not self._slots[index].used:
                return False, deleted if deleted >= 0 else index
            if self._slots[index].entry:
                if self._slots[index].entry.value().key == key:
                    return True, index
            elif deleted < 0:
                deleted = index
            index = (index + 1) & (cap - 1)
        # Bounded even if metadata is corrupt; valid tables always have empties.
        return False, deleted

    def contains(self, key: Self.K) -> Bool:
        """Borrow key; return membership (False if empty), without mutation.

        Expected O(1), worst O(n+d+1).
        """
        return self._probe(key)[0]

    def __contains__(self, key: Self.K) -> Bool:
        """Membership operator; same contract and bounds as contains."""
        return self.contains(key)

    def get(self, key: Self.K) -> Optional[Self.V]:
        """Return an owned value copy, or None for a missing/empty lookup.

        Borrow key, no mutation; expected O(1), worst O(n+d+1), plus copying.
        """
        var found, index = self._probe(key)
        if found:
            return Optional[Self.V](
                self._slots[index].entry.value().value.copy()
            )
        return None

    def borrow_value(
        ref self, key: Self.K
    ) raises -> ref[self._slots[0].entry.value().value] Self.V:
        """Borrow a mapped value; raise if the key is absent or the map is empty.

        A mutable map permits value mutation through the result. The key
        is only used for lookup. End the borrow before structurally mutating,
        moving, or destroying the map. Expected O(1), worst O(n+d+1).
        """
        var found, index = self._probe(key)
        if not found:
            raise Error("hash map key not found")
        return self._slots[index].entry.value().value

    @staticmethod
    def _checked_capacity(requested: Int) raises -> Int:
        if requested < 0:
            raise Error("negative hash container reserve")
        comptime MAX_INT = ((1 << (size_of[Int]() * 8 - 2)) - 1) * 2 + 1
        comptime MAX_SLOTS = MAX_INT // max(1, size_of[_Slot[Self.K, Self.V]]())
        var cap = 8
        if cap > MAX_SLOTS:
            raise Error("hash container allocation is too large")
        while cap // 2 < requested:
            if cap > MAX_SLOTS // 2:
                raise Error("hash container allocation is too large")
            cap *= 2
        return cap

    def _rehash(mut self, cap: Int):
        self._rehash_prefix(cap, self.capacity())

    def _rehash_prefix(mut self, cap: Int, end: Int):
        # All live entries are before end. The old probe chains are
        # irrelevant because this pass reads only occupied optionals.
        var fresh = List[_Slot[Self.K, Self.V]](
            length=cap, fill=_Slot[Self.K, Self.V]()
        )
        for i in range(end):
            if self._slots[i].entry:
                var entry = self._slots[i].entry.take()
                var index = Int(Self.hash_key(entry.key) & UInt64(cap - 1))
                while fresh[index].used:
                    index = (index + 1) & (cap - 1)
                fresh[index].entry = entry^
                fresh[index].used = True
        self._slots = fresh^
        self._occupied = self._size

    def reserve(mut self, count: Int) raises:
        """Ensure room for count total live entries, not count extra entries.

        Negative/unrepresentable requests raise before mutation. Zero or a
        satisfied request is O(1), preserves tombstones, and never shrinks.
        Growth costs expected O(Cnew+Cold+n), worst O(Cnew+Cold+n²).
        Hashing and element moves must not raise; allocation follows List.
        """
        if count < 0:
            raise Error("negative hash container reserve")
        if count <= self.capacity() // 2:
            return
        self._rehash(Self._checked_capacity(count))

    def insert(mut self, var key: Self.K, var value: Self.V) raises -> Bool:
        """Consume key/value; return True if new, False if replacing.

        Equal-key replacement retains the ORIGINAL key, destroys the incoming
        key and old value, and owns the new value. New entries own both inputs.
        Expected amortized O(1); individual growth/cleanup is expected O(C),
        worst O(C+n²). Without rehash, worst O(n+d+1). No stable addresses/order.
        Capacity errors precede table mutation (owned arguments are consumed).
        """
        return self._insert[True](key^, value^)

    def _insert[
        replace: Bool
    ](mut self, var key: Self.K, var value: Self.V) raises -> Bool:
        # A unique index can reject a conflict in this same probe, before
        # growth or replacement. Public insert retains assign-on-hit semantics.
        var found, index = self._probe(key)
        if found:
            comptime if replace:
                self._slots[index].entry.value().value = value^
            return False
        if self._size + 1 > self.capacity() // 2:
            self.reserve(self._size + 1)
            _, index = self._probe(key)
        elif self._occupied + 1 > self.capacity() - self.capacity() // 4:
            self._rehash(self.capacity())
            _, index = self._probe(key)
        if not self._slots[index].used:
            self._occupied += 1
        self._slots[index].entry = HashEntry[Self.K, Self.V](key^, value^)
        self._slots[index].used = True
        self._size += 1
        return True

    def _update_existing(mut self, key: Self.K, var value: Self.V):
        # The owner of a secondary index has already proved membership.
        var found, index = self._probe(key)
        debug_assert(found, "missing index entry")
        self._slots[index].entry.value().value = value^

    def _shrink_if_sparse(mut self):
        # Opt-in for owners requiring space linear in the live population.
        var cap = self.capacity()
        if cap > 8 and self._size <= cap // 8:
            self._rehash(cap // 2)

    def remove(mut self, key: Self.K) -> Bool:
        """Borrow key, destroy its entry if present, return whether removed.

        Missing/empty is False. Preserve a tombstone, never shrink or rehash.
        Expected O(1), worst O(n+d+1), plus element destruction.
        """
        var found, index = self._probe(key)
        if found:
            self._slots[index].entry = None
            self._size -= 1
        return found

    def retain(mut self, keep: Some[def(Self.K, Self.V) -> Bool]) -> Int:
        """Return the number removed and rebuild with no tombstones.

        Borrow each live pair once, in unspecified order. End prior borrows
        first. Never reenter the map from the predicate. Survivors move,
        empty releases storage. Expected O(C+1), worst O(C+k²+1) for
        k survivors. See docs/blue1/hash_retain.md.
        """
        var kept = 0
        for i in range(self.capacity()):
            if not self._slots[i].entry:
                continue
            ref row = self._slots[i].entry.value()
            if not keep(row.key, row.value):
                self._slots[i].entry = None
                continue
            # Only overwrite processed, vacant positions. No probe uses
            # the stale 'used' bits before the fresh table is installed.
            if kept != i:
                var entry = self._slots[i].entry.take()
                self._slots[kept].entry = entry^
            kept += 1
        var removed = self._size - kept
        self._size = kept
        # The old capacity already fits kept at half load. Doubling up
        # to it cannot overflow, so there is no fallible step after edits.
        var cap = 8 if kept else 0
        while cap // 2 < kept:
            cap *= 2
        self._rehash_prefix(cap, kept)
        return removed

    def clear(mut self):
        """Destroy all entries and tombstones, retain capacity; O(C+1).

        Previously returned copies/snapshots remain valid. Empty is allowed.
        """
        for i in range(self.capacity()):
            self._slots[i] = _Slot[Self.K, Self.V]()
        self._size = 0
        self._occupied = 0

    def entries(self) -> List[HashEntry[Self.K, Self.V]]:
        """Return an independent owned snapshot in unspecified order.

        No mutation; empty yields an empty list. O(C+n) time, O(n) result slots,
        plus deep copy costs. Generated map copy costs O(C) plus payload copies.
        """
        var result = List[HashEntry[Self.K, Self.V]](capacity=self._size)
        for i in range(self.capacity()):
            if self._slots[i].entry:
                result.append(self._slots[i].entry.value().copy())
        return result^

    def keys(self) -> List[Self.K]:
        """Return independent owned keys; same snapshot contract as entries."""
        var result = List[Self.K](capacity=self._size)
        for i in range(self.capacity()):
            if self._slots[i].entry:
                result.append(self._slots[i].entry.value().key.copy())
        return result^
