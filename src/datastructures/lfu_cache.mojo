"""Least frequent, then least recent. See docs/blue1/lfu_cache.md."""

from std.sys import size_of
from .lru_cache import CacheEntry
from .ordered_map import OrderedMap


@fieldwise_init
struct _Use(Comparable, ImplicitlyCopyable):
    var count: UInt64
    var age: UInt64

    def __lt__(self, other: Self) -> Bool:
        return self.count < other.count or (
            self.count == other.count and self.age < other.age
        )

    def __eq__(self, other: Self) -> Bool:
        return self.count == other.count and self.age == other.age


@fieldwise_init
struct _Resident[K: Movable & Deinitable, V: Movable & Deinitable](Movable):
    var entry: CacheEntry[Self.K, Self.V]
    var use: _Use

    def into_entry(deinit self) -> CacheEntry[Self.K, Self.V]:
        return self.entry^


struct LFUCache[K: Comparable & Copyable & Deinitable, V: Movable & Deinitable](
    Movable, Sized
):
    """Count successful reads and writes, using last access to break ties."""

    comptime Entry = CacheEntry[Self.K, Self.V]
    comptime Resident = _Resident[Self.K, Self.V]
    var _slots: List[Optional[Self.Resident]]
    var _by_key: OrderedMap[Self.K, Int]
    var _by_use: OrderedMap[_Use, Int]
    var _next: UInt64
    var _limit: Int

    def __init__(out self, limit: Int) raises:
        """Reserve limit slots. Reject negative or overflowing sizes."""
        if limit < 0 or limit > Int.max // size_of[Optional[Self.Resident]]():
            raise Error("invalid LFU capacity")
        self._limit = limit
        self._slots = List[Optional[Self.Resident]](capacity=limit)
        self._by_key = OrderedMap[Self.K, Int]()
        self._by_use = OrderedMap[_Use, Int]()
        self._next = 0

    def __len__(self) -> Int:
        """Return the number of bindings in O(1)."""
        return len(self._slots)

    def capacity(self) -> Int:
        """Return the fixed entry limit in O(1)."""
        return self._limit

    def _first(self) -> Int:
        # Nonempty. Every live frequency is positive.
        return self._by_use.lower_bound(_Use(0, 0)).value().value

    def victim(self) -> Optional[Self.K]:
        """Copy the next eviction key, or None if empty, in O(log(n+2))."""
        if len(self):
            return self._slots[self._first()].value().entry.key.copy()
        return None

    def frequency(self, key: Self.K) -> Optional[UInt64]:
        """Read a count or None in O(log(n+2)), without touching the key."""
        if case .some(i) = self._by_key.get(key):
            return self._slots[i].value().use.count
        return None

    def peek(
        self, key: Self.K
    ) raises -> ref[self._slots[0].value().entry.value] Self.V:
        """Borrow until mutation without a hit. Miss raises. O(log(n+2))."""
        return self._slots[self._by_key[key]].value().entry.value

    def _set_use(mut self, i: Int, use: _Use):
        _ = self._by_use.remove(self._slots[i].value().use)
        self._slots[i].value().use = use
        _ = self._by_use.insert_or_assign(use, i)

    def _hit(mut self, i: Int) raises:
        var count = self._slots[i].value().use.count
        if count == UInt64.max or self._next == UInt64.max:
            raise Error("LFU counter exhausted")
        self._set_use(i, _Use(count + 1, self._next))
        self._next += 1

    def touch(mut self, key: Self.K) raises -> Bool:
        """Record a hit in O(log(n+2)). Return False on miss."""
        if case .some(i) = self._by_key.get(key):
            self._hit(i)
            return True
        return False

    def get(
        mut self, key: Self.K
    ) raises -> Optional[Self.V] where conforms_to(Self.V, Copyable):
        """Record and copy a hit, else None. O(log(n+2)) plus copying."""
        if case .some(i) = self._by_key.get(key):
            self._hit(i)
            return self._slots[i].value().entry.value.copy()
        return None

    def put(
        mut self, var key: Self.K, var value: Self.V
    ) raises -> Optional[Self.Entry]:
        """Consume and admit or count a hit. Transfer any victim in O(log(n+2)).
        """
        if not self._limit:
            return Self.Entry(key^, value^)
        if case .some(i) = self._by_key.get(key):
            self._hit(i)
            self._slots[i].value().entry.value = value^
            return None
        if self._next == UInt64.max:
            raise Error("LFU counter exhausted")

        var slot = len(self)
        var gone: Optional[Self.Entry] = None
        if slot == self._limit:
            slot = self._first()
            var old = self._slots[slot].take()
            _ = self._by_key.remove(old.entry.key)
            _ = self._by_use.remove(old.use)
            gone = old^.into_entry()
        else:
            self._slots.append(None)
        var use = _Use(1, self._next)
        self._next += 1
        _ = self._by_key.insert_or_assign(key.copy(), slot)
        _ = self._by_use.insert_or_assign(use, slot)
        self._slots[slot] = Self.Resident(Self.Entry(key^, value^), use)
        return gone^
