"""Sorted owning flat set. See docs/flat-containers.md."""

from std.collections import ImmSpan

from .bounds import _bound_index


def _set_before[
    T: Copyable & Deinitable & Comparable, upper: Bool
](value: T, key: T) -> Bool:
    comptime if upper:
        return not (key < value)
    return value < key


struct FlatSet[T: Copyable & Deinitable & Comparable](Copyable, Movable, Sized):
    """Own sorted keys, unique under strict-weak-order equivalence of `<`.

    `<` must be pure and define a strict weak ordering; `==` is not used.
    Snapshots copy and survive mutation. The read-only view borrows the set.
    Element copy semantics determine independence of snapshot payloads.
    O(C+1) storage for retained List capacity C. Copy takes O(C+n+1), move
    O(1), destruction O(n+1). Bounds assume constant-cost element operations
    and exclude allocator costs. See the contract for the search invariant.
    """

    var _values: List[Self.T]

    def __init__(out self):
        """Create an empty set in O(1)."""
        self._values = List[Self.T]()

    def __init__(out self, keys: ImmSpan[Self.T, _]):
        """Copy m keys in any order, keeping the first of equivalent keys.

        O(m log(m+1)) comparisons and moves, O(m+1) space. Same result as
        inserting the keys one by one. Empty input creates an empty set.
        """
        self = Self()
        _ = self.insert_range(keys)

    def __len__(self) -> Int:
        """Return the live key count in O(1), zero if empty."""
        return len(self._values)

    def _bound[upper: Bool](self, key: Self.T) -> Int:
        return _bound_index(self._values, key, _set_before[Self.T, upper])

    def __contains__(self, key: Self.T) -> Bool:
        """Equivalent-key membership, O(log(n+1)); False if absent/empty."""
        var i = self._bound[False](key)
        return i < len(self) and not (key < self._values[i])

    def insert(mut self, var key: Self.T) -> Bool:
        """Consume key; True if new, False if equivalent key already exists.

        Preserve the original key on duplicates. O(log(n+1)) comparisons,
        O(n+1) worst-case moves including growth; duplicates only search.
        Empty insertion succeeds. No snapshots are invalidated.
        """
        var i = self._bound[False](key)
        if i < len(self) and not (key < self._values[i]):
            return False
        self._values.insert(i, key^)
        return True

    def insert_range(mut self, keys: ImmSpan[Self.T, _]) -> Int:
        """Copy m keys in any order and return the number of new ones.

        Equivalent to inserting them one by one: a stored key wins, then the
        first incoming one. O(n + m log(m+1)) comparisons and moves with
        O(n+m) temporary space. Empty input is a no-op.
        """
        if not len(keys):
            return 0
        var before = len(self)
        var incoming = List[Self.T](capacity=len(keys))
        incoming.extend(keys)
        sort[stable=True](incoming, lambda a, b: a < b)

        # Pop from both tails. The result holds the complete strictly larger
        # suffix in reverse order.
        var result = List[Self.T](capacity=before + len(keys))
        while len(incoming):
            var last = incoming.pop()
            while len(incoming) and not (incoming[len(incoming) - 1] < last):
                last = incoming.pop()
            while len(self) and last < self._values[len(self) - 1]:
                result.append(self._values.pop())
            if not len(self) or self._values[len(self) - 1] < last:
                result.append(last^)
        while len(self):
            result.append(self._values.pop())
        result.reverse()
        self._values = result^
        return len(self) - before

    def delete(mut self, key: Self.T) -> Bool:
        """Destroy an equivalent key if present. Textbook name for remove."""
        return self.remove(key)

    def search(self, key: Self.T) -> Bool:
        """Test equivalent-key membership. Textbook name for `in`."""
        return key in self

    def minimum(self) raises -> Self.T:
        """Copy the least key in O(1). Raise if empty."""
        if not len(self):
            raise Error("flat set is empty")
        return self._values[0].copy()

    def maximum(self) raises -> Self.T:
        """Copy the greatest key in O(1). Raise if empty."""
        if not len(self):
            raise Error("flat set is empty")
        return self._values[len(self) - 1].copy()

    def successor(self, key: Self.T) -> Optional[Self.T]:
        """Copy the least key greater than the query, which may be absent.

        Textbook name for upper_bound. O(log(n+1)), None if there is none.
        """
        return self.upper_bound(key)

    def predecessor(self, key: Self.T) -> Optional[Self.T]:
        """Copy the greatest key less than the query, which may be absent.

        O(log(n+1)), None if there is none.
        """
        var i = self._bound[False](key)
        if not i:
            return None
        return Optional[Self.T](self._values[i - 1].copy())

    def remove(mut self, key: Self.T) -> Bool:
        """Destroy an equivalent key; False if absent/empty, True if removed.

        O(log(n+1)) comparisons and O(n) worst-case shifts; retain capacity.
        """
        var i = self._bound[False](key)
        if i == len(self) or key < self._values[i]:
            return False
        _ = self._values.pop(i)
        return True

    def lower_bound(self, key: Self.T) -> Optional[Self.T]:
        """Copy first key not less than query, O(log(n+1)); None at end/empty.
        """
        var i = self._bound[False](key)
        if i == len(self):
            return None
        return Optional[Self.T](self._values[i].copy())

    def upper_bound(self, key: Self.T) -> Optional[Self.T]:
        """Copy first key greater than query, O(log(n+1)); None at end/empty."""
        var i = self._bound[True](key)
        if i == len(self):
            return None
        return Optional[Self.T](self._values[i].copy())

    def values_view(self) -> Span[Self.T, origin_of(self._values[0])]:
        """Borrow all sorted keys in O(1), with an empty span for an empty set.

        The read-only view allocates nothing. End its use before mutating,
        moving, or destroying the set.
        """
        return self._values[:]

    def to_list(self) -> List[Self.T]:
        """Copy sorted keys, O(n+1) time/output space; empty list if empty."""
        var result = List[Self.T](capacity=len(self))
        for value in self._values:
            result.append(value.copy())
        return result^

    def clear(mut self):
        """Destroy all keys in O(n+1), retain capacity; empty is a no-op."""
        self._values.clear()
