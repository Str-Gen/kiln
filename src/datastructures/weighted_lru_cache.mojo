"""Charge-bounded recency order. See docs/blue1/weighted_lru_cache.md."""

from .ordered_index import OrderedIndex


@fieldwise_init
struct WeightedEntry[K: Movable & Deinitable, V: Movable & Deinitable](
    Copyable where conforms_to(K, Copyable) and conforms_to(V, Copyable),
    Movable,
):
    """Owned victim with its original key, value and charge."""

    var key: Self.K
    var value: Self.V
    var weight: UInt64


@fieldwise_init
struct _Charged[V: Movable & Deinitable](Movable):
    var payload: Self.V
    var weight: UInt64

    def take(deinit self) -> Self.V:
        return self.payload^


struct WeightedLRUCache[
    K: Copyable & Deinitable & Hashable & Equatable, V: Movable & Deinitable
](Movable, Sized):
    """Own bindings with nonnegative charges summing to at most the budget."""

    comptime Entry = WeightedEntry[Self.K, Self.V]
    var _order: OrderedIndex[Self.K, _Charged[Self.V]]
    var _budget: UInt64
    var _total: UInt64

    def __init__(out self, budget: UInt64):
        """Start empty in O(1). A zero budget still admits zero weights."""
        self._order = OrderedIndex[Self.K, _Charged[Self.V]]()
        self._budget = budget
        self._total = 0

    def __len__(self) -> Int:
        """Return the number of records in O(1)."""
        return len(self._order)

    def budget(self) -> UInt64:
        """Return the charge limit in O(1)."""
        return self._budget

    def weight(self) -> UInt64:
        """Return the total charge in O(1)."""
        return self._total

    def weight_of(self, key: Self.K) raises -> UInt64:
        """Read a charge without promoting. Raise on miss. Expected O(1)."""
        var i = self._order._map.borrow_value(key)
        return self._order._slots[i].value().value.weight

    def peek(
        self, key: Self.K
    ) raises -> ref[self._order._slots[0].value().value.payload] Self.V:
        """Borrow until mutation without refreshing. Raise on miss. Expected O(1).
        """
        var i = self._order._map.borrow_value(key)
        return self._order._slots[i].value().value.payload

    def touch(mut self, key: Self.K) -> Bool:
        """Promote in expected O(1). A miss returns False unchanged."""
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
            return self._order._slots[i].value().value.payload.copy()
        return None

    def _take_at(mut self, i: Int) -> Self.Entry:
        var key, charged = self._order._take_at(i).into_pair()
        var weight = charged.weight
        self._total -= weight
        return Self.Entry(key^, charged^.take(), weight)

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

    def _trim(mut self, limit: UInt64) -> List[Self.Entry]:
        var victims = List[Self.Entry]()
        while self._total > limit:
            victims.append(self._take_at(self._order._head))
        return victims^

    def set_budget(mut self, budget: UInt64) -> List[Self.Entry]:
        """Install the charge limit and transfer the shortest excess prefix.

        End borrows first. If empty or within budget return an empty List.
        Trailing zero weights survive budget zero. For k victims, expected
        amortized O(k+1), worst O(1+k*(P+1)) at peak population P.
        """
        self._budget = budget
        return self._trim(budget)

    def put(
        mut self, var key: Self.K, var value: Self.V, weight: UInt64
    ) raises -> List[Self.Entry]:
        """Consume and promote, returning victims in eviction order.

        Overweight inputs raise before any change, including replacement.
        Expected amortized O(1 + victims) time and O(1 + victims) output.
        """
        if weight > self._budget:
            raise Error("weight exceeds cache budget")
        var remaining = self._total
        if case .some(i) = self._order._map.get(key):
            remaining -= self._order._slots[i].value().value.weight
        self._order._assign_recent(key^, _Charged[Self.V](value^, weight))

        # Remaining charges exclude the tail. Compare before adding so
        # even a transient sum above UInt64.max is never formed.
        self._total = remaining
        var victims = self._trim(self._budget - weight)
        self._total += weight
        return victims^

    def keys(self) -> List[Self.K]:
        """Copy keys from least to most recent in O(n+1) time and space."""
        return self._order.keys()
