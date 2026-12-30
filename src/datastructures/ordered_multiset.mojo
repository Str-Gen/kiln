"""Stable owning multiset. See docs/ordered-map-multiset.md."""

from std.sys import size_of
from .red_black_tree import RedBlackTree, _Link, _RBNode


@fieldwise_init
struct _Occurrence[T: Copyable & Deinitable & Comparable](
    Comparable, Copyable, Movable
):
    var value: Self.T
    # Consecutive among live equivalents, so two lookups give their count.
    # Removal takes the oldest or all of them, which keeps this true.
    var ordinal: Int

    def __lt__(self, other: Self) -> Bool:
        return self.value < other.value

    def __eq__(self, other: Self) -> Bool:
        return self.value == other.value


def _precedes[
    T: Copyable & Deinitable & Comparable
](item: _Occurrence[T], key: T) -> Bool:
    return item.value < key


def _not_after[
    T: Copyable & Deinitable & Comparable
](item: _Occurrence[T], key: T) -> Bool:
    return not (key < item.value)


struct OrderedMultiSet[T: Copyable & Deinitable & Comparable](
    Copyable, Movable, Sized
):
    """Own every occurrence, including unequal payloads equivalent under `<`.

    `<` must be a stable strict weak ordering. Equivalent occurrences enumerate
    in insertion order; remove_one removes the oldest remaining occurrence.
    Queries return copies, never borrows. Copies own independent nodes, using
    element copy semantics. Storage O(n); costs assume constant-cost element
    operations/allocation, with actual comparison/copy/destruction costs added.
    """

    var _tree: RedBlackTree[_Occurrence[Self.T]]

    def __init__(out self):
        """Construct empty in O(1)."""
        self._tree = RedBlackTree[_Occurrence[Self.T]]()

    @staticmethod
    def from_sorted_runs(runs: List[Tuple[Self.T, Int]]) raises -> Self:
        """Expand sorted (value, positive count) pairs, copying each occurrence.

        Check order and total node bytes before building. Empty is valid.
        O(n+1) time and logarithmic stack. See docs/blue1/sorted_multiset.md.
        """
        comptime LIMIT = Int.max // size_of[_RBNode[_Occurrence[Self.T]]]()
        var n = 0
        for i in range(len(runs)):
            var count = runs[i][1]
            if count <= 0 or count > LIMIT - n:
                raise Error("invalid multiset run length")
            if i and runs[i][0] < runs[i - 1][0]:
                raise Error("descending multiset runs")
            n += count

        var run = 0
        var used = 0

        def take() {imm runs, mut run, mut used} -> Self.T:
            var value = runs[run][0].copy()
            used += 1
            if used == runs[run][1]:
                run += 1
                used = 0
            return value^

        return Self._bulk(n, take)

    @staticmethod
    def from_sorted(
        left: List[Self.T], right: List[Self.T] = []
    ) raises -> Self:
        """Copy one or two sorted Lists, taking left first on ties.

        Reject descending inputs or node-byte overflow before allocation.
        O(n+1) time and logarithmic stack. Empty Lists are valid.
        """
        comptime LIMIT = Int.max // size_of[_RBNode[_Occurrence[Self.T]]]()
        if len(left) > LIMIT - len(right):
            raise Error("multiset is too large")
        for i in range(1, len(left)):
            if left[i] < left[i - 1]:
                raise Error("descending left multiset input")
        for i in range(1, len(right)):
            if right[i] < right[i - 1]:
                raise Error("descending right multiset input")

        var a = 0
        var b = 0

        def take() {imm left, imm right, mut a, mut b} -> Self.T:
            if a == len(left) or (b < len(right) and right[b] < left[a]):
                b += 1
                return right[b - 1].copy()
            a += 1
            return left[a - 1].copy()

        return Self._bulk(len(left) + len(right), take)

    @staticmethod
    def _bulk(n: Int, take: Some[def() -> Self.T]) -> Self:
        # Positions are consecutive within every run of equivalents.
        var position = 0

        def next() {imm take, mut position} -> _Occurrence[Self.T]:
            position += 1
            return _Occurrence[Self.T](take(), position - 1)

        var result = Self()
        result._tree = RedBlackTree[_Occurrence[Self.T]]._bulk(n, next)
        return result^

    def __len__(self) -> Int:
        """Total number of occurrences (not distinct keys), O(1)."""
        return len(self._tree)

    def insert(mut self, var value: Self.T):
        """Consume one occurrence; append after equivalents, O(log(n+1))."""
        var parent: _Link = None
        var before: _Link = None
        var current = self._tree._root
        var right = False
        while current:
            parent = current
            right = not (value < self._tree._node(current)[].key.value)
            if right:
                before = current
            current = self._tree._child(current, right)
        var ordinal = 0
        if before:
            ref newest = self._tree._node(before)[].key
            if not (newest.value < value):
                ordinal = newest.ordinal + 1
        var added = self._tree._allocate(
            _Occurrence[Self.T](value^, ordinal), parent, True
        )
        self._tree._attach_leaf(added, parent, right)

    def __contains__(self, key: Self.T) -> Bool:
        """Comparator-equivalent membership, O(log(n+1)); False if absent/empty.
        """
        return Bool(self._first(key))

    def search(self, key: Self.T) -> Bool:
        """Textbook name for `__contains__`: same result and cost."""
        return key in self

    def _bound[upper: Bool](self, key: Self.T) -> _Link:
        # First occurrence not less than key, or greater than it if upper.
        var current = self._tree._root
        var result: _Link = None
        while current:
            var node = self._tree._node(current)
            var before: Bool
            comptime if upper:
                before = _not_after(node[].key, key)
            else:
                before = _precedes(node[].key, key)
            if before:
                current = node[].right
            else:
                result = current
                current = node[].left
        return result

    def _last[inclusive: Bool](self, key: Self.T) -> _Link:
        # Last occurrence less than key, or not greater than it if inclusive.
        var current = self._tree._root
        var result: _Link = None
        while current:
            var node = self._tree._node(current)
            var before: Bool
            comptime if inclusive:
                before = _not_after(node[].key, key)
            else:
                before = _precedes(node[].key, key)
            if before:
                result = current
                current = node[].right
            else:
                current = node[].left
        return result

    def _first(self, key: Self.T) -> _Link:
        var link = self._bound[False](key)
        if link and not (key < self._tree._node(link)[].key.value):
            return link
        return None

    def _copy_value(self, link: _Link) -> Optional[Self.T]:
        if not link:
            return None
        return self._tree._node(link)[].key.value.copy()

    def remove_one(mut self, key: Self.T) -> Bool:
        """Destroy oldest equivalent occurrence, O(log(n+1)); False if absent.
        """
        var link = self._first(key)
        if not link:
            return False
        self._tree._remove_link(link)
        return True

    def delete(mut self, key: Self.T) -> Bool:
        """Textbook name for `remove_one`: same result and cost."""
        return self.remove_one(key)

    def remove_all(mut self, key: Self.T) -> Int:
        """Destroy all k equivalent occurrences; return k (0 when absent).

        O(log(n+1) + k) worst-case time, O(1) auxiliary space.
        """
        var removed = self.count(key)
        if removed <= 4:
            for _ in range(removed):
                _ = self.remove_one(key)
            return removed
        # Cutting has a higher fixed cost, so short runs go one by one.
        # Longer runs come out in one piece instead of rebalancing k times.
        var size = len(self)
        var run = self._tree._cut[_precedes[Self.T]](key)
        self._tree._concat(run._cut[_not_after[Self.T]](key))
        self._tree._size = size - removed
        return removed

    def count(self, key: Self.T) -> Int:
        """Count equivalents, O(log(n+1)) worst case; 0 if absent/empty."""
        var first = self._first(key)
        if not first:
            return 0
        var last = self._last[True](key)
        return (
            self._tree._node(last)[].key.ordinal
            - self._tree._node(first)[].key.ordinal
            + 1
        )

    def lower_bound(self, key: Self.T) -> Optional[Self.T]:
        """Copy first value not less than query, O(log(n+1)); None at end/empty.
        """
        return self._copy_value(self._bound[False](key))

    def upper_bound(self, key: Self.T) -> Optional[Self.T]:
        """Copy first value greater than query, O(log(n+1)); None at end/empty.
        """
        return self._copy_value(self._bound[True](key))

    def minimum(self) raises -> Self.T:
        """Copy the oldest least value, O(log(n+1)); raise Error when empty."""
        return self._tree.minimum().value.copy()

    def maximum(self) raises -> Self.T:
        """Copy the newest greatest value, O(log(n+1)); raise Error when empty.
        """
        return self._tree.maximum().value.copy()

    def successor(self, key: Self.T) -> Optional[Self.T]:
        """Textbook name for `upper_bound`: same result and cost."""
        return self.upper_bound(key)

    def predecessor(self, key: Self.T) -> Optional[Self.T]:
        """Copy the last value less than query, or None; O(log(n+1)).

        The query need not be present. Among equivalents, copy the newest.
        """
        return self._copy_value(self._last[False](key))

    def values(self) -> List[Self.T]:
        """Copy sorted occurrences, O(n) time/output space; empty list if empty.
        """
        var result = List[Self.T](capacity=len(self))
        var current = self._tree._root
        while self._tree._child(current, False):
            current = self._tree._child(current, False)
        while current:
            result.append(self._tree._node(current)[].key.value.copy())
            current = self._tree._successor(current)
        return result^

    def clear(mut self):
        """Destroy all occurrences, O(n) time/O(1) extra; empty is a no-op."""
        self._tree.clear()
