"""Stable owning multiset. See docs/ordered-map-multiset.md."""

from .red_black_tree import RedBlackTree, _Link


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
