"""Comparator-unique owning map. See docs/ordered-map-multiset.md."""

from .red_black_tree import RedBlackTree, _Link


enum MapTransfer(Equatable, ImplicitlyCopyable, Writable):
    """Only moved changes ownership. Missing refers to the source key."""

    case moved
    case missing
    case conflict

    def __eq__(self, other: Self) -> Bool:
        return self._get_enum_discriminant() == other._get_enum_discriminant()


@fieldwise_init
struct MapEntry[K: Copyable & Deinitable, V: Copyable & Deinitable](
    Copyable, Movable
):
    """Owning key/value snapshot; copying delegates to K.copy and V.copy."""

    var key: Self.K
    var value: Self.V


@fieldwise_init
struct _MapRecord[
    K: Copyable & Deinitable & Comparable, V: Copyable & Deinitable
](Comparable, Copyable, Movable):
    var key: Self.K
    var value: Self.V

    def __lt__(self, other: Self) -> Bool:
        return self.key < other.key

    def __eq__(self, other: Self) -> Bool:
        return self.key == other.key


struct OrderedMap[
    K: Copyable & Deinitable & Comparable, V: Copyable & Deinitable
](Copyable, Movable, Sized):
    """Own one entry per strict-weak-order equivalence class of K's `<`.

    Queries copy results; no borrowed access or handles escape. Mutation cannot
    invalidate snapshots. Copies own independent nodes and use element copy
    semantics. Costs below assume constant-cost element operations/allocation;
    add actual comparison, copying and destruction costs. Storage is O(n).
    """

    var _tree: RedBlackTree[_MapRecord[Self.K, Self.V]]

    def __init__(out self):
        """Construct empty in O(1)."""
        self._tree = RedBlackTree[_MapRecord[Self.K, Self.V]]()

    def __len__(self) -> Int:
        """Number of comparator-unique entries, O(1)."""
        return len(self._tree)

    def _bound[upper: Bool](self, key: Self.K) -> _Link:
        var current = self._tree._root
        var result: _Link = None
        while current:
            var node = self._tree._node(current)
            var before: Bool
            comptime if upper:
                before = not (key < node[].key.key)
            else:
                before = node[].key.key < key
            if before:
                current = node[].right
            else:
                result = current
                current = node[].left
        return result

    def _find(self, key: Self.K) -> _Link:
        var link = self._bound[False](key)
        if link and not (key < self._tree._node(link)[].key.key):
            return link
        return None

    def insert_or_assign(mut self, var key: Self.K, var value: Self.V) -> Bool:
        """Consume both arguments, O(log(n+1)); True if inserted, False if replaced.

        Replacing an equivalent key preserves the ORIGINAL key and destroys the
        incoming key and old value. No default value construction is required.
        """
        var link = self._find(key)
        if link:
            self._tree._node(link)[].key.value = value^
            return False
        return self._tree.insert(_MapRecord[Self.K, Self.V](key^, value^))

    def __contains__(self, key: Self.K) -> Bool:
        """Comparator-equivalent membership, O(log(n+1)); False if missing."""
        return Bool(self._find(key))

    def get(self, key: Self.K) -> Optional[Self.V]:
        """Copy the mapped value in O(log(n+1)); None when absent/empty."""
        var link = self._find(key)
        if not link:
            return None
        return Optional[Self.V](self._tree._node(link)[].key.value.copy())

    def search(self, key: Self.K) -> Optional[Self.V]:
        """Textbook name for `get`: same result and cost."""
        return self.get(key)

    def __getitem__(self, key: Self.K) raises -> Self.V:
        """Copy the mapped value in O(log(n+1)); raise Error when missing."""
        var link = self._find(key)
        if not link:
            raise Error("ordered map key not found")
        return self._tree._node(link)[].key.value.copy()

    def remove(mut self, key: Self.K) -> Bool:
        """Destroy an equivalent entry, O(log(n+1)); False if absent/empty."""
        var link = self._find(key)
        if not link:
            return False
        self._tree._remove_link(link)
        return True

    def delete(mut self, key: Self.K) -> Bool:
        """Textbook name for `remove`: same result and cost."""
        return self.remove(key)

    def transfer_to(
        mut self, key: Self.K, mut destination: Self
    ) -> MapTransfer:
        """Relink the matching node into a distinct map without copying it.

        Missing source or equivalent destination key leaves both unchanged.
        O(log(n+2) + log(m+2)) worst case, O(1) scratch. No allocation.
        """
        var link = self._find(key)
        if not link:
            return MapTransfer.missing
        if not self._tree._transfer_unique(link, destination._tree):
            return MapTransfer.conflict
        return MapTransfer.moved

    def _entry(self, link: _Link) -> MapEntry[Self.K, Self.V]:
        var node = self._tree._node(link)
        return MapEntry[Self.K, Self.V](
            node[].key.key.copy(), node[].key.value.copy()
        )

    def lower_bound(self, key: Self.K) -> Optional[MapEntry[Self.K, Self.V]]:
        """Copy first entry with key not less than query, O(log(n+1)); None at end.
        """
        var link = self._bound[False](key)
        if not link:
            return None
        return Optional[MapEntry[Self.K, Self.V]](self._entry(link))

    def upper_bound(self, key: Self.K) -> Optional[MapEntry[Self.K, Self.V]]:
        """Copy first entry with key greater than query, O(log(n+1)); None at end.
        """
        var link = self._bound[True](key)
        if not link:
            return None
        return Optional[MapEntry[Self.K, Self.V]](self._entry(link))

    def minimum(self) raises -> MapEntry[Self.K, Self.V]:
        """Copy the entry with the least key, O(log(n+1)); raise when empty."""
        return self._extreme[False]()

    def maximum(self) raises -> MapEntry[Self.K, Self.V]:
        """Copy the entry with the greatest key, O(log(n+1)); raise when empty.
        """
        return self._extreme[True]()

    def _extreme[right: Bool](self) raises -> MapEntry[Self.K, Self.V]:
        var current = self._tree._root
        if not current:
            raise Error("ordered map is empty")
        while self._tree._child(current, right):
            current = self._tree._child(current, right)
        return self._entry(current)

    def successor(self, key: Self.K) -> Optional[MapEntry[Self.K, Self.V]]:
        """Textbook name for `upper_bound`: same result and cost."""
        return self.upper_bound(key)

    def predecessor(self, key: Self.K) -> Optional[MapEntry[Self.K, Self.V]]:
        """Copy the entry with the greatest key less than query, or None.

        O(log(n+1)). The query key need not be present.
        """
        var current = self._tree._root
        var found: _Link = None
        while current:
            var node = self._tree._node(current)
            if node[].key.key < key:
                found = current
                current = node[].right
            else:
                current = node[].left
        if not found:
            return None
        return self._entry(found)

    def entries(self) -> List[MapEntry[Self.K, Self.V]]:
        """Copy sorted entries; O(n) time/output space, O(1) extra; empty list if empty.
        """
        var result = List[MapEntry[Self.K, Self.V]](capacity=len(self))
        var current = self._tree._root
        if not current:
            return result^
        while self._tree._child(current, False):
            current = self._tree._child(current, False)
        while current:
            result.append(self._entry(current))
            current = self._tree._successor(current)
        return result^

    def clear(mut self):
        """Destroy all entries, O(n) time/O(1) extra space; empty is a no-op."""
        self._tree.clear()
