"""Owning red-black ordered set; CLRS fourth edition, Chapter 13.

Opaque links avoid recursive Mojo type definitions. The tree exclusively owns
all reachable nodes; allocation/reclamation are confined to _allocate/_destroy.
No pointer escapes the public API. See docs/red-black-tree.md for safety and cost.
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


struct RedBlackTree[T: Copyable & Deinitable & Comparable](
    Copyable, Movable, Sized
):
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
        # tree, under construction, or exclusively held during a transfer.
        return link.value().unsafe_bitcast[_RBNode[Self.T]]()

    def _allocate(self, var key: Self.T, parent: _Link, red: Bool) -> _Link:
        var owner = OwnedPointer(_RBNode[Self.T](key^, parent, None, None, red))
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
        return result

    def __len__(self) -> Int:
        """Return unique key count in O(1)."""
        return self._size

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
        return self._insert(key^, False)

    def _insert(mut self, var key: Self.T, duplicates: Bool) -> Bool:
        var (parent, right, available) = self._insertion_point(key, duplicates)
        if not available:
            return False
        var added = self._allocate(key^, parent, True)
        self._attach_leaf(added, parent, right)
        return True

    def _insertion_point(
        self, key: Self.T, duplicates: Bool
    ) -> Tuple[_Link, Bool, Bool]:
        # Internal multiset path inserts at upper_bound: rotations preserve
        # in-order occurrence order even when equivalent keys move left.
        var parent: _Link = None
        var current = self._root
        var right = False
        while current:
            parent = current
            if key < self._node(current)[].key:
                right = False
            elif self._node(current)[].key < key:
                right = True
            elif duplicates:
                right = True
            else:
                return (parent, right, False)
            current = self._child(current, right)
        return (parent, right, True)

    def _attach_leaf(mut self, added: _Link, parent: _Link, right: Bool):
        # Takes ownership of a detached red leaf with this parent field.
        if parent:
            self._set_child(parent, right, added)
        else:
            self._root = added
        self._size += 1
        _ = self._insert_fix(added)

    def _insert_fix(mut self, var current: _Link) -> Bool:
        # Return whether the root was recolored black, which adds one black
        # node to every root-to-leaf path.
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
        var grew = self._red(root)
        self._set_red(root, False)
        return grew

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
        self._unlink_single(victim)
        self._destroy(victim)

    def _unlink_single(mut self, victim: _Link):
        # The caller owns the detached allocation on return. Requires
        # at most one child. Repair can rotate ancestors of victim.
        var child = self._child(victim, False)
        if not child:
            child = self._child(victim, True)
        var parent = self._node(victim)[].parent
        var was_red = self._red(victim)
        self._replace(parent, victim, child)
        if not was_red:
            self._delete_fix(child, parent)
        self._size -= 1

    def _transfer_unique(
        mut self, victim: _Link, mut destination: Self
    ) -> Bool:
        # Requires a live source node. Finish all comparisons before
        # detaching it. The two trees have disjoint allocations.
        var node = self._node(victim)
        var (parent, right, available) = destination._insertion_point(
            node[].key, False
        )
        if not available:
            return False
        if node[].left and node[].right:
            var successor = self._successor(victim)
            self._unlink_single(successor)
            # Repair may have moved victim. Substitute its immediate
            # successor at its CURRENT location, preserving shape and color.
            var sub = self._node(successor)
            self._replace(node[].parent, victim, successor)
            sub[].left = node[].left
            sub[].right = node[].right
            sub[].red = node[].red
            if sub[].left:
                self._node(sub[].left)[].parent = successor
            if sub[].right:
                self._node(sub[].right)[].parent = successor
        else:
            self._unlink_single(victim)
        node[].parent = parent
        node[].left = None
        node[].right = None
        node[].red = True
        destination._attach_leaf(victim, parent, right)
        return True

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
        var found = self._bound(key, True)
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

    # Bulk primitives. Black height counts black nodes on any path from a
    # detached root down to a missing leaf, including the root itself.

    @staticmethod
    def _bulk(n: Int, take: Some[def() -> Self.T]) -> Self:
        # Build from n calls to take, which yields nondescending keys. O(n+1)
        # time without comparisons, O(log(n+1)) stack.
        var result = Self()
        # Every level above floor(log2(n)) is full. A singleton stays black.
        var level = 0
        var size = n
        while size > 1:
            size //= 2
            level += 1
        result._root = result._build(n, max(1, level), take)
        result._size = n
        return result^

    def _build(
        self, n: Int, red_level: Int, take: Some[def() -> Self.T]
    ) -> _Link:
        if not n:
            return None
        # Consume exactly n keys in order. The returned subtree is
        # detached only at its root. Every child has one owning parent.
        var left = self._build(n // 2, red_level - 1, take)
        var link = self._allocate(take(), None, red_level == 0)
        var right = self._build(n - 1 - n // 2, red_level - 1, take)
        var node = self._node(link)
        node[].left = left
        node[].right = right
        if left:
            self._node(left)[].parent = link
        if right:
            self._node(right)[].parent = link
        return link

    def _black_height(self) -> Int:
        var height = 0
        var current = self._root
        while current:
            height += Int(not self._red(current))
            current = self._child(current, False)
        return height

    def _join(
        mut self,
        height: Int,
        pivot: _Link,
        other: _Link,
        other_height: Int,
        other_right: Bool,
    ) -> Int:
        # CLRS Problem 13-2. Link pivot and the detached tree at other beside
        # this tree: self, pivot, other in key order when other_right, else
        # other, pivot, self. Both roots must be black or null and the heights
        # exact. Return the new black height; the caller maintains _size.
        # Time is O(1 + |height - other_height|).
        var side = other_right
        var gap = height - other_height
        var shorter = other
        if gap < 0:
            gap = -gap
            side = not side
            shorter = self._root
            self._root = other
        # Follow the spine facing the shorter tree to a black node of its
        # height. A red pivot there keeps every black height equal.
        var parent: _Link = None
        var current = self._root
        while gap > 0 or self._red(current):
            gap -= Int(not self._red(current))
            parent = current
            current = self._child(current, side)
        self._set_child(pivot, side, shorter)
        self._set_child(pivot, not side, current)
        self._node(pivot)[].parent = parent
        self._node(pivot)[].red = True
        if shorter:
            self._node(shorter)[].parent = pivot
        if current:
            self._node(current)[].parent = pivot
        if parent:
            self._set_child(parent, side, pivot)
        else:
            self._root = pivot
        return max(height, other_height) + Int(self._insert_fix(pivot))

    def _cut[
        K: AnyType, //, before: def(Self.T, K) thin -> Bool
    ](mut self, key: K) -> Self:
        # Keep the in-order prefix satisfying before and return the rest.
        # The predicate must be monotone in key order. Joining the pieces
        # hanging off one search path telescopes to O(log(n+1)) time.
        # Links stay valid. Neither _size is set: the caller must do that.
        var node: _Link = None
        var right = False
        var current = self._root
        while current:
            node = current
            right = before(self._node(current)[].key, key)
            current = self._child(current, right)
        self._root = None
        var rest = Self()
        var height = 0
        var rest_height = 0
        var path_height = 0
        while node:
            # Read everything still needed before the join relinks this node.
            var parent = self._node(node)[].parent
            var next_right = node == self._child(parent, True)
            var was_red = self._red(node)
            var sibling = self._child(node, not right)
            var sibling_height = path_height + Int(self._red(sibling))
            if sibling:
                self._node(sibling)[].parent = None
                self._set_red(sibling, False)
            if right:
                height = self._join(
                    height, node, sibling, sibling_height, False
                )
            else:
                rest_height = rest._join(
                    rest_height, node, sibling, sibling_height, True
                )
            path_height += Int(not was_red)
            node = parent
            right = next_right
        return rest^

    def _concat(mut self, var other: Self):
        # Append a tree whose keys all follow these. O(log(n+m+1)) time.
        # Links stay valid. _size is not set: the caller must do that.
        if not self._root:
            swap(self._root, other._root)
        if not other._root:
            return
        var pivot = other._root
        while other._child(pivot, False):
            pivot = other._child(pivot, False)
        other._unlink_single(pivot)
        _ = self._join(
            self._black_height(),
            pivot,
            other._root,
            other._black_height(),
            True,
        )
        # Every node now belongs to this tree.
        other._root = None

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
