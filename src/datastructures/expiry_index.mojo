"""Deterministic deadlines under caller clock control. See docs/blue1/expiry_index.md."""

from .ordered_map import OrderedMap
from .stable_vector import StableHandle
from .handle_heap import HandleHeap


@fieldwise_init
struct _Due[K: Copyable & Deinitable](Comparable, Copyable, Movable):
    var at: UInt64
    var ticket: UInt64
    var key: Self.K

    def __lt__(self, other: Self) -> Bool:
        return self.at < other.at or (
            self.at == other.at and self.ticket < other.ticket
        )

    def __eq__(self, other: Self) -> Bool:
        return self.at == other.at and self.ticket == other.ticket

    def take_key(deinit self) -> Self.K:
        return self.key^


@fieldwise_init
struct _Schedule(Copyable, Movable):
    var at: UInt64
    var handle: StableHandle


struct ExpiryIndex[K: Comparable & Copyable & Deinitable](Movable, Sized):
    """Keep one live deadline per comparator-equivalent key."""

    var _by_key: OrderedMap[Self.K, _Schedule]
    var _heap: HandleHeap[_Due[Self.K]]
    var _now: UInt64
    var _next: UInt64

    def __init__(out self):
        """Start empty at time zero in O(1)."""
        self._by_key = OrderedMap[Self.K, _Schedule]()
        self._heap = HandleHeap[_Due[Self.K]]()
        self._now = 0
        self._next = 0

    def __len__(self) -> Int:
        """Return the number of schedules in O(1)."""
        return len(self._by_key)

    def now(self) -> UInt64:
        """Return the last sweep time in O(1)."""
        return self._now

    def next_deadline(self) -> Optional[UInt64]:
        """Return the first deadline or None in O(1), without copying a key."""
        if len(self._heap):
            return self._heap._data[0].key.at
        return None

    def deadline(self, key: Self.K) -> Optional[UInt64]:
        """Return this key's deadline or None in O(log(n+2))."""
        if case .some(schedule) = self._by_key.get(key):
            return schedule.at
        return None

    def schedule(mut self, var key: Self.K, at: UInt64) raises -> Bool:
        """Consume and schedule, returning False on refresh.

        O(log(n+2)) for refresh, amortized for insertion. Ties use the
        latest scheduling ticket. Ticket exhaustion raises unchanged.
        """
        if not len(self):
            self._next = 0
        if self._next == UInt64.max:
            raise Error("expiry ticket exhausted")
        var due = _Due[Self.K](at, self._next, key.copy())
        var handle: StableHandle
        if case .some(old) = self._by_key.get(key):
            self._heap.update(old.handle, due^)
            handle = old.handle.copy()
        else:
            handle = self._heap.push(due^)
        self._next += 1
        return self._by_key.insert_or_assign(key^, _Schedule(at, handle^))

    def cancel(mut self, key: Self.K) raises -> Bool:
        """Remove a schedule in O(log(n+2)), returning False on miss."""
        if case .some(old) = self._by_key.get(key):
            _ = self._heap.erase(old.handle)
            _ = self._by_key.remove(key)
            return True
        return False

    def expire(mut self, now: UInt64) raises -> List[Self.K]:
        """Advance and transfer all keys due through now, earliest first.

        Reject a backward clock unchanged. O(1 + returned * log(n+2)).
        """
        if now < self._now:
            raise Error("expiry clock went backwards")
        self._now = now
        var keys = List[Self.K]()
        while len(self._heap) and self._heap._data[0].key.at <= now:
            var due = self._heap.pop()
            _ = self._by_key.remove(due.key)
            keys.append(due^.take_key())
        return keys^
