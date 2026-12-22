"""Stable owning multiset. See docs/ordered-map-multiset.md."""

from std.sys import size_of
from .red_black_tree import RedBlackTree, _Link, _RBNode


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

    var _tree: RedBlackTree[Self.T]

    def __init__(out self):
        """Construct empty in O(1)."""
        self._tree = RedBlackTree[Self.T]()

    @staticmethod
    def from_sorted_runs(runs: List[Tuple[Self.T, Int]]) raises -> Self:
        """Expand sorted (value, positive count) pairs, copying each occurrence.

        Check order and total node bytes before building. Empty is valid.
        O(n+1) time and logarithmic stack. See docs/blue1/sorted_multiset.md.
        """
        comptime LIMIT = Int.max // size_of[_RBNode[Self.T]]()
        var n = 0
        for i in range(len(runs)):
            var count = runs[i][1]
            if count <= 0 or count > LIMIT - n:
                raise Error("invalid multiset run length")
            if i and runs[i][0] < runs[i - 1][0]:
                raise Error("descending multiset runs")
            n += count

        def take(mut run: Int, mut used: Int) {imm runs} -> Self.T:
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
        comptime LIMIT = Int.max // size_of[_RBNode[Self.T]]()
        if len(left) > LIMIT - len(right):
            raise Error("multiset is too large")
        for i in range(1, len(left)):
            if left[i] < left[i - 1]:
                raise Error("descending left multiset input")
        for i in range(1, len(right)):
            if right[i] < right[i - 1]:
                raise Error("descending right multiset input")

        def take(mut a: Int, mut b: Int) {imm left, imm right} -> Self.T:
            if a == len(left) or (b < len(right) and right[b] < left[a]):
                b += 1
                return right[b - 1].copy()
            a += 1
            return left[a - 1].copy()

        return Self._bulk(len(left) + len(right), take)

    @staticmethod
    def _bulk(n: Int, take: Some[def(mut Int, mut Int) -> Self.T]) -> Self:
        var result = Self()
        # Every level above floor(log2(n)) is full. A singleton stays black.
        var level = 0
        var size = n
        while size > 1:
            size //= 2
            level += 1
        var a = 0
        var b = 0
        var root = result._build(n, max(1, level), take, a, b)
        result._tree._root = root
        result._tree._size = n
        return result^

    def _build(
        self,
        n: Int,
        red_level: Int,
        take: Some[def(mut Int, mut Int) -> Self.T],
        mut a: Int,
        mut b: Int,
    ) -> _Link:
        if not n:
            return None
        # Consume exactly n occurrences in order. The returned subtree is
        # detached only at its root. Every child has one owning parent.
        var left = self._build(n // 2, red_level - 1, take, a, b)
        var link = self._tree._allocate(take(a, b), None, red_level == 0)
        var right = self._build(n - 1 - n // 2, red_level - 1, take, a, b)
        var node = self._tree._node(link)
        node[].left = left
        node[].right = right
        if left:
            self._tree._node(left)[].parent = link
        if right:
            self._tree._node(right)[].parent = link
        return link

    def __len__(self) -> Int:
        """Total number of occurrences (not distinct keys), O(1)."""
        return len(self._tree)

    def insert(mut self, var value: Self.T):
        """Consume one occurrence; append after equivalents, O(log(n+1))."""
        _ = self._tree._insert(value^, True)

    def __contains__(self, key: Self.T) -> Bool:
        """Comparator-equivalent membership, O(log(n+1)); False if absent/empty.
        """
        return key in self._tree

    def _first(self, key: Self.T) -> _Link:
        var link = self._tree._bound(key, False)
        if link and not (key < self._tree._node(link)[].key):
            return link
        return None

    def remove_one(mut self, key: Self.T) -> Bool:
        """Destroy oldest equivalent occurrence, O(log(n+1)); False if absent.
        """
        var link = self._first(key)
        if not link:
            return False
        self._tree._remove_link(link)
        return True

    def remove_all(mut self, key: Self.T) -> Int:
        """Destroy all k equivalent occurrences; return k (0 when absent).

        Repeated removal costs O((k+1) log(n+1)) time, O(1) auxiliary space.
        """
        var removed = 0
        while self.remove_one(key):
            removed += 1
        return removed

    def count(self, key: Self.T) -> Int:
        """Count k equivalents by walking, O(log(n+1)+k); 0 if absent/empty."""
        var current = self._first(key)
        var result = 0
        while current:
            if key < self._tree._node(current)[].key:
                break
            result += 1
            current = self._tree._successor(current)
        return result

    def lower_bound(self, key: Self.T) -> Optional[Self.T]:
        """Copy first value not less than query, O(log(n+1)); None at end/empty.
        """
        var link = self._tree._bound(key, False)
        if not link:
            return None
        return Optional[Self.T](self._tree._node(link)[].key.copy())

    def upper_bound(self, key: Self.T) -> Optional[Self.T]:
        """Copy first value greater than query, O(log(n+1)); None at end/empty.
        """
        var link = self._tree._bound(key, True)
        if not link:
            return None
        return Optional[Self.T](self._tree._node(link)[].key.copy())

    def values(self) -> List[Self.T]:
        """Copy sorted occurrences, O(n) time/output space; empty list if empty.
        """
        return self._tree.to_list()

    def clear(mut self):
        """Destroy all occurrences, O(n) time/O(1) extra; empty is a no-op."""
        self._tree.clear()
