"""Least recently used bindings. See docs/blue1/lru_cache.md."""

from .ordered_index import OrderedIndex


@fieldwise_init
struct CacheEntry[K: Movable & Deinitable, V: Movable & Deinitable](Movable):
    """Owned pair transferred to the caller on eviction."""

    var key: Self.K
    var value: Self.V


struct LRUCache[
    K: Copyable & Deinitable & Hashable & Equatable, V: Movable & Deinitable
](Movable, Sized):
    """Bound the number of live bindings. Hits and writes promote to the tail.
    """

    comptime Entry = CacheEntry[Self.K, Self.V]
    var _order: OrderedIndex[Self.K, Self.V]
    var _limit: Int

    def __init__(out self, limit: Int) raises:
        """Start empty in O(1). Reject negative limits before allocation."""
        if limit < 0:
            raise Error("negative cache capacity")
        self._limit = limit
        self._order = OrderedIndex[Self.K, Self.V]()

    def __len__(self) -> Int:
        """Return the number of live bindings in O(1)."""
        return len(self._order)

    def capacity(self) -> Int:
        """Return the maximum number of live bindings in O(1)."""
        return self._limit

    def peek(
        self, key: Self.K
    ) raises -> ref[self._order._slots[0].value().value] Self.V:
        """Borrow until mutation without refreshing. Raise on miss. Expected O(1).
        """
        var i = self._order._map.borrow_value(key)
        return self._order._slots[i].value().value

    def touch(mut self, key: Self.K) -> Bool:
        """Promote a hit in expected O(1). A miss returns False unchanged."""
        if case .some(i) = self._order._map.get(key):
            self._order._promote(i)
            return True
        return False

    def get(
        mut self, key: Self.K
    ) -> Optional[Self.V] where conforms_to(Self.V, Copyable):
        """Promote and copy a hit, else None. Expected O(1) plus copying."""
        if case .some(i) = self._order._map.get(key):
            self._order._promote(i)
            return self._order._slots[i].value().value.copy()
        return None

    def _take_at(mut self, i: Int) -> Self.Entry:
        var key, value = self._order._take_at(i).into_pair()
        return Self.Entry(key^, value^)

    def remove(mut self, key: Self.K) -> Optional[Self.Entry]:
        """Transfer the stored entry without refreshing any other key.

        Empty or missing returns None unchanged. End peek borrows first.
        Expected amortized O(1), worst O(P+1) for peak population P.
        """
        if case .some(i) = self._order._map.get(key):
            return self._take_at(i)
        return None

    def pop_lru(mut self) -> Optional[Self.Entry]:
        """Transfer the least recent entry, or None unchanged when empty.

        End peek borrows first. Preserve the limit. Expected amortized
        O(1), worst O(P+1) for peak population P.
        """
        if len(self) == 0:
            return None
        return self._take_at(self._order._head)

    def set_capacity(mut self, limit: Int) raises -> List[Self.Entry]:
        """Install a nonnegative limit and transfer oldest excess entries.

        Negative limits raise unchanged. No excess returns an empty List.
        End borrows first. For k victims, expected amortized O(k+1),
        worst O(1+k*(P+1)) at peak P. Growth reserves no cache storage.
        """
        if limit < 0:
            raise Error("negative cache capacity")
        var count = max(0, len(self) - limit)
        var victims = List[Self.Entry](capacity=count)
        for _ in range(count):
            victims.append(self._take_at(self._order._head))
        self._limit = limit
        return victims^

    def put(
        mut self, var key: Self.K, var value: Self.V
    ) raises -> Optional[Self.Entry]:
        """Consume and promote. Transfer any victim in expected amortized O(1).
        """
        if self._limit == 0:
            return Self.Entry(key^, value^)
        self._order._assign_recent(key^, value^)
        if len(self) > self._limit:
            return self._take_at(self._order._head)
        return None

    def keys(self) -> List[Self.K]:
        """Copy keys from least to most recent in O(n+1) time and space."""
        return self._order.keys()
