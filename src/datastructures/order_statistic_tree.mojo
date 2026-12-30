"""Owning red-black ordered set; CLRS fourth edition, Chapters 13 and 17.

Opaque links avoid recursive Mojo type definitions. The tree exclusively owns
all reachable nodes; allocation/reclamation are confined to _allocate/_destroy.
No pointer escapes the public API. See docs/order-statistic-tree.md for safety and cost.
"""

from std.memory import OwnedPointer
from std.origin import MutUntrackedOrigin

comptime _Link = Optional[Pointer[NoneType, MutUntrackedOrigin]]


@fieldwise_init
struct _RBNode[T: Copyable & Deinitable](Movable):
    var key: Self.T
    var parent: _Link
    var left: _Link
    var right: _Link
    var red: Bool
    var subtree_size: Int


struct OrderStatisticTree[T: Copyable & Deinitable & Comparable](
    Copyable, Movable, Sized
):
    """Unique owning keys with O(log(n+1)) search, updates, rank and select.

    Bounds assume O(1) key operations and allocation/free of one fixed-size
    node. Storage is O(n), without a resizable node directory. `<` must be a
    stable strict weak ordering. Keys a and b are equivalent when neither
    a < b nor b < a; duplicate insertion preserves the original. Returned keys
    are copies. Tree walking and destruction are iterative; copying uses O(log n)
    recursive stack space and O(n) time.

    Balancing mirrors RedBlackTree; keep fixes in sync. Metadata maintenance is
    confined to clone, ancestor repair, and the two nodes in each rotation.
    """

    var _root: _Link
    var _size: Int

    def __init__(out self):
        """Construct an empty tree in O(1)."""
        self._root = None
        self._size = 0

    def __init__(out self, *, copy: Self):
        """Copy all nodes and colors independently in O(n) time."""
        self._root = copy._clone(copy._root, None)
        self._size = copy._size

    def __init__(out self, *, deinit move: Self):
        """Transfer exclusive ownership in O(1)."""
        self._root = move._root
        self._size = move._size

    def __deinit__(deinit self):
        self.clear()

    def _node(
        self, link: _Link
    ) -> Pointer[_RBNode[Self.T], MutUntrackedOrigin]:
        # Every non-null link points to a live _RBNode[Self.T] owned by this
        # tree (or to a node under construction during cloning).
        return link.value().unsafe_bitcast[_RBNode[Self.T]]()

    def _allocate(self, var key: Self.T, parent: _Link, red: Bool) -> _Link:
        var owner = OwnedPointer(
            _RBNode[Self.T](key^, parent, None, None, red, 1)
        )
        var allocation = owner^.unsafe_take_allocation()
        # Transfer ownership into the tree graph. _destroy reverses this once
        # the node has been unlinked; pointers are never independently freed.
        return _Link(allocation^.unsafe_leak().unsafe_bitcast[NoneType]())

    def _destroy(self, link: _Link):
        # The allocation originated in OwnedPointer and contains exactly one
        # initialized node. Reconstruct its owner to destroy key and storage.
        _ = OwnedPointer[_RBNode[Self.T]](
            unsafe_from_raw_pointer=self._node(link)
        )

    def _clone(self, source: _Link, parent: _Link) -> _Link:
        if not source:
            return None
        var node = self._node(source)
        var result = self._allocate(node[].key.copy(), parent, node[].red)
        self._node(result)[].left = self._clone(node[].left, result)
        self._node(result)[].right = self._clone(node[].right, result)
        self._recompute(result)
        return result

    def __len__(self) -> Int:
        """Return unique key count in O(1)."""
        return self._size

    def _subtree_size(self, link: _Link) -> Int:
        if not link:
            return 0
        return self._node(link)[].subtree_size

    def _recompute(self, link: _Link):
        var node = self._node(link)
        node[].subtree_size = (
            1
            + self._subtree_size(node[].left)
            + self._subtree_size(node[].right)
        )

    def _repair_sizes(self, var current: _Link):
        while current:
            self._recompute(current)
            current = self._node(current)[].parent

    def select(self, var k: Int) raises -> Self.T:
        """Copy zero-based kth key in worst-case O(log(n+1)) time.

        Raise Error when k < 0 or k >= len(self), including empty trees.
        Does not mutate or expose stored keys; O(1) auxiliary space.
        """
        if k < 0 or k >= self._size:
            raise Error("selection index out of range")
        var current = self._root
        while current:
            var node = self._node(current)
            var left_size = self._subtree_size(node[].left)
            if k < left_size:
                current = node[].left
            elif k == left_size:
                return node[].key.copy()
            else:
                k -= left_size + 1
                current = node[].right
        raise Error("invalid subtree sizes")

    def rank(self, key: Self.T) -> Int:
        """Count keys strictly less than borrowed key in O(log(n+1)).

        Key need not exist. Empty trees return zero. No mutation or copies;
        O(1) auxiliary space. Uses the same strict weak ordering as insert.
        """
        return self._rank_by[Self.T.__lt__](key)

    def _rank_by[
        K: Copyable & Deinitable, //, before: def(Self.T, K) thin -> Bool
    ](self, key: K) -> Int:
        # Count a prefix without materializing a whole record as a probe.
        # The predicate must be monotone in the tree's in-order sequence.
        var result = 0
        var current = self._root
        while current:
            var node = self._node(current)
            if before(node[].key, key):
                result += self._subtree_size(node[].left) + 1
                current = node[].right
            else:
                current = node[].left
        return result

    def _red(self, link: _Link) -> Bool:
        return Bool(link) and self._node(link)[].red

    def _set_red(mut self, link: _Link, red: Bool):
        if link:
            self._node(link)[].red = red

    def _child(self, link: _Link, right: Bool) -> _Link:
        if not link:
            return None
        if right:
            return self._node(link)[].right
        return self._node(link)[].left

    def _set_child(mut self, link: _Link, right: Bool, child: _Link):
        if right:
            self._node(link)[].right = child
        else:
            self._node(link)[].left = child

    def _replace(mut self, parent: _Link, old: _Link, new: _Link):
        if not parent:
            self._root = new
        else:
            self._set_child(parent, self._node(parent)[].right == old, new)
        if new:
            self._node(new)[].parent = parent

    def _rotate(mut self, root: _Link, left: Bool):
        # left=True promotes the right child; False is the mirror rotation.
        var pivot = self._child(root, left)
        var inner = self._child(pivot, not left)
        self._set_child(root, left, inner)
        if inner:
            self._node(inner)[].parent = root
        self._replace(self._node(root)[].parent, root, pivot)
        self._set_child(pivot, not left, root)
        self._node(root)[].parent = pivot
        # Demoted root first; pivot depends on its new size.
        self._recompute(root)
        self._recompute(pivot)

    def _find(self, key: Self.T) -> _Link:
        var current = self._root
        while current:
            var node = self._node(current)
            if key < node[].key:
                current = node[].left
            elif node[].key < key:
                current = node[].right
            else:
                return current
        return None

    def __contains__(self, key: Self.T) -> Bool:
        """Test ordering-equivalent membership in O(log(n+1)) time."""
        return Bool(self._find(key))

    def search(self, key: Self.T) -> Bool:
        """Textbook name for `__contains__`: same result and cost."""
        return key in self

    def insert(mut self, var key: Self.T) -> Bool:
        """Consume key; True if new, False if equivalent key already exists.

        O(log(n+1)) time with one fixed-size allocation for a new key.
        """
        var parent: _Link = None
        var current = self._root
        var right = False
        while current:
            parent = current
            if key < self._node(current)[].key:
                right = False
            elif self._node(current)[].key < key:
                right = True
            else:
                return False
            current = self._child(current, right)
        var added = self._allocate(key^, parent, True)
        if parent:
            self._set_child(parent, right, added)
        else:
            self._root = added
        self._repair_sizes(parent)
        self._size += 1
        self._insert_fix(added)
        return True

    def _insert_fix(mut self, var current: _Link):
        var parent = self._node(current)[].parent
        while self._red(parent):
            var grand = self._node(parent)[].parent
            var parent_is_left = parent == self._child(grand, False)
            var uncle = self._child(grand, parent_is_left)
            if self._red(uncle):
                self._set_red(parent, False)
                self._set_red(uncle, False)
                self._set_red(grand, True)
                current = grand
            else:
                if current == self._child(parent, parent_is_left):
                    current = parent
                    self._rotate(current, parent_is_left)
                    parent = self._node(current)[].parent
                    grand = self._node(parent)[].parent
                self._set_red(parent, False)
                self._set_red(grand, True)
                self._rotate(grand, not parent_is_left)
            parent = self._node(current)[].parent
        var root = self._root
        self._set_red(root, False)

    def remove(mut self, key: Self.T) -> Bool:
        """Remove an equivalent key in O(log(n+1)); False when absent."""
        var victim = self._find(key)
        if not victim:
            return False
        if self._child(victim, False) and self._child(victim, True):
            var successor = self._child(victim, True)
            while self._child(successor, False):
                successor = self._child(successor, False)
            var replacement = self._node(successor)[].key.copy()
            self._node(victim)[].key = replacement^
            victim = successor
        var child = self._child(victim, False)
        if not child:
            child = self._child(victim, True)
        var parent = self._node(victim)[].parent
        var was_red = self._red(victim)
        self._replace(parent, victim, child)
        # The physical successor removal path also reaches the replaced key.
        self._repair_sizes(parent)
        if not was_red:
            self._delete_fix(child, parent)
        self._destroy(victim)
        self._size -= 1
        return True

    def delete(mut self, key: Self.T) -> Bool:
        """Textbook name for `remove`: same result and cost."""
        return self.remove(key)

    def _delete_fix(mut self, var current: _Link, var parent: _Link):
        # Missing children are black leaves. Carry their parent separately;
        # there is no shared mutable sentinel and no null dereference.
        while current != self._root and not self._red(current):
            var is_left = current == self._child(parent, False)
            var sibling = self._child(parent, is_left)
            if self._red(sibling):
                self._set_red(sibling, False)
                self._set_red(parent, True)
                self._rotate(parent, is_left)
                sibling = self._child(parent, is_left)
            if not self._red(self._child(sibling, False)) and not self._red(
                self._child(sibling, True)
            ):
                self._set_red(sibling, True)
                current = parent
                parent = self._node(current)[].parent
            else:
                if not self._red(self._child(sibling, is_left)):
                    self._set_red(self._child(sibling, not is_left), False)
                    self._set_red(sibling, True)
                    self._rotate(sibling, not is_left)
                    sibling = self._child(parent, is_left)
                self._set_red(sibling, self._red(parent))
                self._set_red(parent, False)
                self._set_red(self._child(sibling, is_left), False)
                self._rotate(parent, is_left)
                current = self._root
                parent = None
        self._set_red(current, False)

    def minimum(self) raises -> Self.T:
        """Copy the least key in O(log(n+1)); raise Error when empty."""
        if not self._root:
            raise Error("minimum of empty tree")
        var current = self._root
        while self._child(current, False):
            current = self._child(current, False)
        return self._node(current)[].key.copy()

    def maximum(self) raises -> Self.T:
        """Copy the greatest key in O(log(n+1)); raise Error when empty."""
        if not self._root:
            raise Error("maximum of empty tree")
        var current = self._root
        while self._child(current, True):
            current = self._child(current, True)
        return self._node(current)[].key.copy()

    def successor(self, key: Self.T) -> Optional[Self.T]:
        """Copy the least key greater than `key`, or None; O(log(n+1)).

        `key` need not be stored. No mutation; O(1) auxiliary space.
        """
        var found = self._first_after(key)
        if not found:
            return None
        return self._node(found)[].key.copy()

    def predecessor(self, key: Self.T) -> Optional[Self.T]:
        """Copy the greatest key less than `key`, or None; O(log(n+1)).

        `key` need not be stored. No mutation; O(1) auxiliary space.
        """
        var found = self._last_before(key)
        if not found:
            return None
        return self._node(found)[].key.copy()

    def _first_after(self, key: Self.T) -> _Link:
        var current = self._root
        var result: _Link = None
        while current:
            var node = self._node(current)
            if key < node[].key:
                result = current
                current = node[].left
            else:
                current = node[].right
        return result

    def _last_before(self, key: Self.T) -> _Link:
        # Greatest key strictly less than the query, or null.
        var current = self._root
        var result: _Link = None
        while current:
            var node = self._node(current)
            if node[].key < key:
                result = current
                current = node[].right
            else:
                current = node[].left
        return result

    def to_list(self) -> List[Self.T]:
        """Copy ascending keys in O(n) time/output space, O(1) extra space."""
        var result = List[Self.T](capacity=self._size)
        var current = self._root
        if not current:
            return result^
        while self._child(current, False):
            current = self._child(current, False)
        while current:
            result.append(self._node(current)[].key.copy())
            if self._child(current, True):
                current = self._child(current, True)
                while self._child(current, False):
                    current = self._child(current, False)
            else:
                var parent = self._node(current)[].parent
                while parent and current == self._child(parent, True):
                    current = parent
                    parent = self._node(current)[].parent
                current = parent
        return result^

    def clear(mut self):
        """Destroy keys and release all nodes in O(n) time, O(1) extra space."""
        var current = self._root
        while current:
            if self._child(current, False):
                current = self._child(current, False)
            elif self._child(current, True):
                current = self._child(current, True)
            else:
                var parent = self._node(current)[].parent
                if parent:
                    self._set_child(
                        parent, current == self._child(parent, True), None
                    )
                self._destroy(current)
                current = parent
        self._root = None
        self._size = 0
