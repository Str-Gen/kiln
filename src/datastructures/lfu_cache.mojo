"""Least frequent, then least recent. See docs/blue1/lfu_cache.md."""

from std.sys import size_of
from .hash_map import HashMap
from .lru_cache import CacheEntry


@fieldwise_init
struct _Resident[K: Movable & Deinitable, V: Movable & Deinitable](Movable):
    var entry: CacheEntry[Self.K, Self.V]
    var bucket: Int
    # Neighbors in the same bucket, or -1. Older last use comes first.
    var prev: Int
    var next: Int

    def into_entry(deinit self) -> CacheEntry[Self.K, Self.V]:
        return self.entry^


@fieldwise_init
struct _Bucket(ImplicitlyCopyable):
    """All residents with one use count, oldest last use at the head."""

    var count: UInt64
    var head: Int
    var tail: Int
    var prev: Int
    var next: Int


struct LFUCache[
    K: Copyable & Deinitable & Hashable & Equatable, V: Movable & Deinitable
](Movable, Sized):
    """Count successful reads and writes, using last access to break ties.

    A hash map finds a key's slot. Buckets of equal use counts form a linked
    list by increasing count, and each bucket links its slots by last use.
    """

    comptime Entry = CacheEntry[Self.K, Self.V]
    comptime Resident = _Resident[Self.K, Self.V]
    var _slots: List[Optional[Self.Resident]]
    var _by_key: HashMap[Self.K, Int]
    # Bucket 0 is the sentinel of a circular list. Its count is zero.
    var _buckets: List[_Bucket]
    var _free: Int  # Recycled buckets chained by next. 0 ends the chain.
    var _next: UInt64
    var _limit: Int

    def __init__(out self, limit: Int) raises:
        """Reserve limit slots. Reject negative or overflowing sizes."""
        if limit < 0 or limit > Int.max // size_of[Optional[Self.Resident]]():
            raise Error("invalid LFU capacity")
        self._limit = limit
        self._slots = List[Optional[Self.Resident]](capacity=limit)
        self._by_key = HashMap[Self.K, Int]()
        self._buckets = [_Bucket(0, -1, -1, 0, 0)]
        self._free = 0
        self._next = 0

    def __len__(self) -> Int:
        """Return the number of bindings in O(1)."""
        return len(self._slots)

    def capacity(self) -> Int:
        """Return the fixed entry limit in O(1)."""
        return self._limit

    def _first(self) -> Int:
        # Nonempty. The first bucket has the least count.
        return self._buckets[self._buckets[0].next].head

    def victim(self) -> Optional[Self.K]:
        """Copy the next eviction key, or None if empty, in worst-case O(1)."""
        if len(self):
            return self._slots[self._first()].value().entry.key.copy()
        return None

    def frequency(self, key: Self.K) -> Optional[UInt64]:
        """Read a count or None in expected O(1), without touching the key."""
        if case .some(i) = self._by_key.get(key):
            return self._buckets[self._slots[i].value().bucket].count
        return None

    def peek(
        self, key: Self.K
    ) raises -> ref[self._slots[0].value().entry.value] Self.V:
        """Borrow until mutation without a hit. Miss raises. Expected O(1)."""
        return self._slots[self._by_key.borrow_value(key)].value().entry.value

    def _unlink(mut self, i: Int):
        """Detach slot i from its bucket and recycle an emptied bucket."""
        ref resident = self._slots[i].value()
        var b = resident.bucket
        var prev = resident.prev
        var next = resident.next
        if prev < 0:
            self._buckets[b].head = next
        else:
            self._slots[prev].value().next = next
        if next < 0:
            self._buckets[b].tail = prev
        else:
            self._slots[next].value().prev = prev
        if self._buckets[b].head < 0:
            var before = self._buckets[b].prev
            var after = self._buckets[b].next
            self._buckets[before].next = after
            self._buckets[after].prev = before
            self._buckets[b].next = self._free
            self._free = b

    def _bucket_after(mut self, before: Int, count: UInt64) -> Int:
        """Find or link the bucket for count directly after a smaller one."""
        var after = self._buckets[before].next
        if after and self._buckets[after].count == count:
            return after
        var fresh = _Bucket(count, -1, -1, before, after)
        var b = self._free
        if b:
            self._free = self._buckets[b].next
            self._buckets[b] = fresh
        else:
            b = len(self._buckets)
            self._buckets.append(fresh)
        self._buckets[before].next = b
        self._buckets[after].prev = b
        return b

    def _push_recent(mut self, b: Int, i: Int):
        """Record slot i as the most recent use in bucket b."""
        var tail = self._buckets[b].tail
        ref resident = self._slots[i].value()
        resident.bucket = b
        resident.prev = tail
        resident.next = -1
        if tail < 0:
            self._buckets[b].head = i
        else:
            self._slots[tail].value().next = i
        self._buckets[b].tail = i

    def _hit(mut self, i: Int) raises:
        var b = self._slots[i].value().bucket
        var count = self._buckets[b].count
        if count == UInt64.max or self._next == UInt64.max:
            raise Error("LFU counter exhausted")
        self._next += 1
        var after = self._buckets[b].next
        if self._buckets[b].head == self._buckets[b].tail and not (
            after and self._buckets[after].count == count + 1
        ):
            # A lone resident keeps its bucket and stays before the next one.
            self._buckets[b].count = count + 1
            return
        var target = self._bucket_after(b, count + 1)
        self._unlink(i)
        self._push_recent(target, i)

    def touch(mut self, key: Self.K) raises -> Bool:
        """Record a hit in expected O(1). Return False on miss."""
        if case .some(i) = self._by_key.get(key):
            self._hit(i)
            return True
        return False

    def get(
        mut self, key: Self.K
    ) raises -> Optional[Self.V] where conforms_to(Self.V, Copyable):
        """Record and copy a hit, else None. Expected O(1) plus copying."""
        if case .some(i) = self._by_key.get(key):
            self._hit(i)
            return self._slots[i].value().entry.value.copy()
        return None

    def put(
        mut self, var key: Self.K, var value: Self.V
    ) raises -> Optional[Self.Entry]:
        """Consume and admit or count a hit. Transfer any victim.

        Expected amortized O(1). Growing or cleaning the hash map takes
        expected O(n+1) for that call.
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
            self._unlink(slot)
            var old = self._slots[slot].take()
            _ = self._by_key.remove(old.entry.key)
            gone = old^.into_entry()
            # The map just lost a key, so this insertion cannot outgrow it.
            _ = self._by_key.insert(key.copy(), slot)
        else:
            # Growth can raise, so extend the map before the slots.
            _ = self._by_key.insert(key.copy(), slot)
            self._slots.append(None)
        self._next += 1
        self._slots[slot] = Self.Resident(Self.Entry(key^, value^), 0, -1, -1)
        self._push_recent(self._bucket_after(0, 1), slot)
        return gone^
