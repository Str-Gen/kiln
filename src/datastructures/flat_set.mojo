"""Sorted owning flat set and shared bound search. See docs/flat-containers.md."""


def _flat_bound[
    T: Copyable & Deinitable,
    K: Copyable & Deinitable,
    before: def(T, K, Bool) thin -> Bool,
](values: List[T], key: K, upper: Bool) -> Int:
    # [0, lo) precedes the boundary; [hi, n) does not. No key copies.
    var lo = 0
    var hi = len(values)
    while lo < hi:
        var mid = lo + (hi - lo) // 2
        if before(values[mid], key, upper):
            lo = mid + 1
        else:
            hi = mid
    return lo


def _set_before[
    T: Copyable & Deinitable & Comparable
](value: T, key: T, upper: Bool) -> Bool:
    if upper:
        return not (key < value)
    return value < key


struct FlatSet[T: Copyable & Deinitable & Comparable](Copyable, Movable, Sized):
    """Own sorted keys, unique under strict-weak-order equivalence of `<`.

    `<` must be pure and define a strict weak ordering; `==` is not used.
    No references escape: queries and snapshots copy; mutations cannot
    invalidate them. Element copy semantics determine independence of payloads.
    O(C+1) storage for retained List capacity C. Copy takes O(C+n+1), move
    O(1), destruction O(n+1). Bounds assume constant-cost element operations
    and exclude allocator costs. See the contract for the search invariant.
    """

    var _values: List[Self.T]

    def __init__(out self):
        """Create an empty set in O(1)."""
        self._values = List[Self.T]()

    def __len__(self) -> Int:
        """Return the live key count in O(1), zero if empty."""
        return len(self._values)

    def _bound(self, key: Self.T, upper: Bool) -> Int:
        return _flat_bound[Self.T, Self.T, _set_before[Self.T]](
            self._values, key, upper
        )

    def __contains__(self, key: Self.T) -> Bool:
        """Equivalent-key membership, O(log(n+1)); False if absent/empty."""
        var i = self._bound(key, False)
        return i < len(self) and not (key < self._values[i])

    def insert(mut self, var key: Self.T) -> Bool:
        """Consume key; True if new, False if equivalent key already exists.

        Preserve the original key on duplicates. O(log(n+1)) comparisons,
        O(n+1) worst-case moves including growth; duplicates only search.
        Empty insertion succeeds. No snapshots are invalidated.
        """
        var i = self._bound(key, False)
        if i < len(self) and not (key < self._values[i]):
            return False
        self._values.insert(i, key^)
        return True

    def remove(mut self, key: Self.T) -> Bool:
        """Destroy an equivalent key; False if absent/empty, True if removed.

        O(log(n+1)) comparisons and O(n) worst-case shifts; retain capacity.
        """
        var i = self._bound(key, False)
        if i == len(self) or key < self._values[i]:
            return False
        _ = self._values.pop(i)
        return True

    def lower_bound(self, key: Self.T) -> Optional[Self.T]:
        """Copy first key not less than query, O(log(n+1)); None at end/empty.
        """
        var i = self._bound(key, False)
        if i == len(self):
            return None
        return Optional[Self.T](self._values[i].copy())

    def upper_bound(self, key: Self.T) -> Optional[Self.T]:
        """Copy first key greater than query, O(log(n+1)); None at end/empty."""
        var i = self._bound(key, True)
        if i == len(self):
            return None
        return Optional[Self.T](self._values[i].copy())

    def to_list(self) -> List[Self.T]:
        """Copy sorted keys, O(n+1) time/output space; empty list if empty."""
        var result = List[Self.T](capacity=len(self))
        for value in self._values:
            result.append(value.copy())
        return result^

    def clear(mut self):
        """Destroy all keys in O(n+1), retain capacity; empty is a no-op."""
        self._values.clear()
