"""Owning AVL ordered set with exact cached heights.

Opaque links avoid recursive Mojo type definitions. The tree exclusively owns
all reachable nodes; allocation/reclamation are confined to _allocate/_destroy.
No pointer escapes the public API. See docs/avl-tree.md for safety and cost.
"""

from std.memory import OwnedPointer
from std.origin import MutUntrackedOrigin

comptime _Link = Optional[Pointer[NoneType, MutUntrackedOrigin]]


@fieldwise_init
struct _AVLNode[T: Copyable & Deinitable](Movable):
    var key: Self.T
    var parent: _Link
    var left: _Link
    var right: _Link
    var height: Int


struct AVLTree[T: Copyable & Deinitable & Comparable](Copyable, Movable, Sized):
    """Unique owning keys with O(log(n+1)) search, insert and remove.

    Bounds assume O(1) key operations and allocation/free of one fixed-size
    node. Storage is O(n), without a resizable node directory. `<` must be a
    stable strict weak ordering. Equivalent keys compare neither less nor
    greater; duplicate insertion preserves the original. Returned keys are
    copies. Tree walking and destruction are iterative; copying uses O(log n)
    recursive stack space and O(n) time.
    """

    var _root: _Link
    var _size: Int

    def __init__(out self):
        """Construct an empty tree in O(1)."""
        self._root = None
        self._size = 0

    def __init__(out self, *, copy: Self):
        """Copy all nodes and heights independently in O(n) time."""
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
    ) -> Pointer[_AVLNode[Self.T], MutUntrackedOrigin]:
        # Every non-null link points to a live _AVLNode[Self.T] owned by this
        # tree (or to a node under construction during cloning).
        return link.value().unsafe_bitcast[_AVLNode[Self.T]]()

    def _allocate(self, var key: Self.T, parent: _Link, height: Int) -> _Link:
        var owner = OwnedPointer(
            _AVLNode[Self.T](key^, parent, None, None, height)
        )
        var allocation = owner^.unsafe_take_allocation()
        # Transfer ownership into the tree graph. _destroy reverses this once
        # the node has been unlinked; pointers are never independently freed.
        return _Link(allocation^.unsafe_leak().unsafe_bitcast[NoneType]())

    def _destroy(self, link: _Link):
        # The allocation originated in OwnedPointer and contains exactly one
        # initialized node. Reconstruct its owner to destroy key and storage.
        _ = OwnedPointer[_AVLNode[Self.T]](
            unsafe_from_raw_pointer=self._node(link)
        )

    def _clone(self, source: _Link, parent: _Link) -> _Link:
        if not source:
            return None
        var node = self._node(source)
        var result = self._allocate(node[].key.copy(), parent, node[].height)
        self._node(result)[].left = self._clone(node[].left, result)
        self._node(result)[].right = self._clone(node[].right, result)
        return result

    def __len__(self) -> Int:
        """Return unique key count in O(1)."""
        return self._size

    def _height(self, link: _Link) -> Int:
        if not link:
            return 0
        return self._node(link)[].height

    def _refresh(self, link: _Link):
        var node = self._node(link)
        node[].height = 1 + max(
            self._height(node[].left), self._height(node[].right)
        )

    def _balance(self, link: _Link) -> Int:
        var node = self._node(link)
        return self._height(node[].left) - self._height(node[].right)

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

    def _rotate(mut self, root: _Link, left: Bool) -> _Link:
        # left=True promotes the right child; False is the mirror rotation.
        var pivot = self._child(root, left)
        var inner = self._child(pivot, not left)
        self._set_child(root, left, inner)
        if inner:
            self._node(inner)[].parent = root
        self._replace(self._node(root)[].parent, root, pivot)
        self._set_child(pivot, not left, root)
        self._node(root)[].parent = pivot
        # Refresh the demoted node before its new parent.
        self._refresh(root)
        self._refresh(pivot)
        return pivot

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
        var added = self._allocate(key^, parent, 1)
        if parent:
            self._set_child(parent, right, added)
        else:
            self._root = added
        self._size += 1
        self._rebalance(parent)
        return True

    def _rebalance(mut self, var current: _Link):
        # Insertion and deletion change heights only on this ancestor path.
        # Continue to the root: deletion can require several rotations.
        while current:
            self._refresh(current)
            var balance = self._balance(current)
            if balance > 1:
                var child = self._child(current, False)
                if self._balance(child) < 0:
                    _ = self._rotate(child, True)
                current = self._rotate(current, False)
            elif balance < -1:
                var child = self._child(current, True)
                if self._balance(child) > 0:
                    _ = self._rotate(child, False)
                current = self._rotate(current, True)
            current = self._node(current)[].parent

    def remove(mut self, key: Self.T) -> Bool:
        """Remove an equivalent key in O(log(n+1)); False when absent."""
        var victim = self._find(key)
        if not victim:
            return False
        self._remove_link(victim)
        return True

    def delete(mut self, key: Self.T) -> Bool:
        """Textbook name for `remove`: same result and cost."""
        return self.remove(key)

    def _remove_link(mut self, var victim: _Link):
        # Requires a live non-null link belonging to this tree. No caller may
        # retain links across this operation: successor payloads can move.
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
        self._replace(parent, victim, child)
        self._rebalance(parent)
        self._destroy(victim)
        self._size -= 1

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
        return self.upper_bound(key)

    def predecessor(self, key: Self.T) -> Optional[Self.T]:
        """Copy the greatest key less than `key`, or None; O(log(n+1)).

        `key` need not be stored. No mutation; O(1) auxiliary space.
        """
        var found = self._last_before(key)
        if not found:
            return None
        return self._node(found)[].key.copy()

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
            current = self._successor(current)
        return result^

    def lower_bound(self, key: Self.T) -> Optional[Self.T]:
        """Copy first key not less than key; None if absent/empty, O(log(n+1)).

        Borrows key; does not mutate the tree. Add returned key's copy cost.
        """
        var found = self._bound(key, False)
        if found:
            return Optional[Self.T](self._node(found)[].key.copy())
        return None

    def upper_bound(self, key: Self.T) -> Optional[Self.T]:
        """Copy first key greater than key; None if absent/empty, O(log(n+1)).

        Borrows key; does not mutate the tree. Add returned key's copy cost.
        """
        var found = self._bound(key, True)
        if found:
            return Optional[Self.T](self._node(found)[].key.copy())
        return None

    def _bound(self, key: Self.T, upper: Bool) -> _Link:
        var current = self._root
        var result: _Link = None
        while current:
            var node = self._node(current)
            var before = node[].key < key
            if upper:
                before = not (key < node[].key)
            if before:
                current = node[].right
            else:
                result = current
                current = node[].left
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

    def _successor(self, var current: _Link) -> _Link:
        # Requires a live non-null link, with no intervening mutation.
        if self._child(current, True):
            current = self._child(current, True)
            while self._child(current, False):
                current = self._child(current, False)
            return current
        var parent = self._node(current)[].parent
        while parent and current == self._child(parent, True):
            current = parent
            parent = self._node(current)[].parent
        return parent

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
