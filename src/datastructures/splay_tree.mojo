"""Self-adjusting ordered set; see docs/splay-tree.md for the amortized bound.

Boost comparison: boost::intrusive::splaytree (see docs/references.md).
"""


@fieldwise_init
struct _Node[T: Copyable & Deinitable](Copyable, Movable):
    var key: Self.T
    var parent: Int
    var left: Int
    var right: Int


struct SplayTree[T: Copyable & Deinitable & Comparable](
    Copyable, Movable, Sized
):
    """Own unique keys ordered by a stable strict weak ordering `<`.

    Equivalent keys compare neither less nor greater; NaN-like keys violate
    this precondition. Duplicate insertion preserves the original key.
    contains, insert, remove, minimum and maximum splay the accessed node;
    misses, successor and predecessor splay the last visited node. All
    require mutable access.
    Each takes O(log(n+1)) amortized time, O(n+1) worst-case time,
    assuming constant-cost key operations. List growth adds amortized O(1)
    insertion work. No balance or per-operation logarithmic bound is promised.

    Dense List storage with integer links owns all keys. No handles or views
    escape; returned keys and snapshots are independent copies. Live storage
    is O(n), capacity may retain the historical peak until clear. Traversal,
    copying and destruction are iterative. Copy costs O(n), move O(1).
    See docs/splay-tree.md for invariants and the potential argument.
    """

    var _nodes: List[_Node[Self.T]]
    var _root: Int

    def __init__(out self):
        """Create an empty tree in O(1)."""
        self._nodes = List[_Node[Self.T]]()
        self._root = -1

    def __len__(self) -> Int:
        """Return the number of unique keys in O(1)."""
        return len(self._nodes)

    def _rotate(mut self, child: Int):
        # Promote child above its parent while preserving in-order traversal.
        var parent = self._nodes[child].parent
        var grandparent = self._nodes[parent].parent
        if self._nodes[parent].left == child:
            var middle = self._nodes[child].right
            self._nodes[parent].left = middle
            self._nodes[child].right = parent
            if middle != -1:
                self._nodes[middle].parent = parent
        else:
            var middle = self._nodes[child].left
            self._nodes[parent].right = middle
            self._nodes[child].left = parent
            if middle != -1:
                self._nodes[middle].parent = parent
        self._replace_link(grandparent, parent, child)
        self._nodes[parent].parent = child

    def _splay(mut self, index: Int):
        while self._nodes[index].parent != -1:
            var parent = self._nodes[index].parent
            var grandparent = self._nodes[parent].parent
            if grandparent != -1:
                if (self._nodes[parent].left == index) == (
                    self._nodes[grandparent].left == parent
                ):
                    self._rotate(parent)  # zig-zig: parent first
                else:
                    self._rotate(index)  # zig-zag: child twice
            self._rotate(index)  # zig, or second half of a double rotation

    def contains(mut self, key: Self.T) -> Bool:
        """Test membership and splay hit/last visit; empty returns False.

        O(log(n+1)) amortized, O(n+1) worst case; O(1) auxiliary space.
        Key is borrowed; the set of keys is unchanged.
        """
        var current = self._root
        var last = -1
        while current != -1:
            last = current
            if key < self._nodes[current].key:
                current = self._nodes[current].left
            elif self._nodes[current].key < key:
                current = self._nodes[current].right
            else:
                self._splay(current)
                return True
        if last != -1:
            self._splay(last)
        return False

    def search(mut self, key: Self.T) -> Bool:
        """Textbook name for `contains`: same result and cost."""
        return self.contains(key)

    def insert(mut self, var key: Self.T) -> Bool:
        """Consume key; return True if inserted, False if already equivalent.

        Splay the inserted or equivalent node, preserving the old key on a
        duplicate. Empty trees accept the key. O(log(n+1)) amortized,
        O(n+1) worst case including buffer growth; O(1) traversal state.
        Buffer growth may temporarily allocate O(n) additional storage.
        """
        var parent = -1
        var current = self._root
        var left = False
        while current != -1:
            parent = current
            if key < self._nodes[current].key:
                left = True
                current = self._nodes[current].left
            elif self._nodes[current].key < key:
                left = False
                current = self._nodes[current].right
            else:
                self._splay(current)
                return False
        var index = len(self._nodes)
        self._nodes.append(_Node[Self.T](key^, parent, -1, -1))
        if parent == -1:
            self._root = index
        elif left:
            self._nodes[parent].left = index
        else:
            self._nodes[parent].right = index
        self._splay(index)
        return True

    def _replace_link(mut self, parent: Int, old: Int, new: Int):
        if parent == -1:
            self._root = new
        elif self._nodes[parent].left == old:
            self._nodes[parent].left = new
        else:
            self._nodes[parent].right = new
        if new != -1:
            self._nodes[new].parent = parent

    def remove(mut self, key: Self.T) -> Bool:
        """Remove an equivalent key; False if absent (including empty).

        Borrow key and splay the hit/last visit. Join the remaining subtrees
        by splaying the left maximum. O(log(n+1)) amortized, O(n+1) worst
        case; O(1) auxiliary space. No keys or references escape.
        """
        if not self.contains(key):
            return False
        var victim = self._root
        var left = self._nodes[victim].left
        var right = self._nodes[victim].right
        if right != -1:
            self._nodes[right].parent = -1
        self._root = left
        if left == -1:
            self._root = right
        else:
            self._nodes[left].parent = -1
            var maximum = left
            while self._nodes[maximum].right != -1:
                maximum = self._nodes[maximum].right
            self._splay(maximum)
            self._nodes[maximum].right = right
            if right != -1:
                self._nodes[right].parent = maximum

        # Move the last live node into the hole, then repair incoming links.
        var last = len(self._nodes) - 1
        var moved = self._nodes.pop()
        if victim != last:
            self._nodes[victim] = moved^
            var moved_parent = self._nodes[victim].parent
            self._replace_link(moved_parent, last, victim)
            var left = self._nodes[victim].left
            var right = self._nodes[victim].right
            if left != -1:
                self._nodes[left].parent = victim
            if right != -1:
                self._nodes[right].parent = victim
        return True

    def delete(mut self, key: Self.T) -> Bool:
        """Textbook name for `remove`: same result and cost."""
        return self.remove(key)

    def minimum(mut self) raises -> Self.T:
        """Splay and copy the smallest key; raise Error when empty.

        O(log(n+1)) amortized, O(n+1) worst case; O(1) auxiliary space.
        """
        if self._root == -1:
            raise Error("minimum of empty tree")
        var current = self._root
        while self._nodes[current].left != -1:
            current = self._nodes[current].left
        self._splay(current)
        return self._nodes[current].key.copy()

    def maximum(mut self) raises -> Self.T:
        """Splay and copy the largest key; raise Error when empty.

        O(log(n+1)) amortized, O(n+1) worst case; O(1) auxiliary space.
        """
        if self._root == -1:
            raise Error("maximum of empty tree")
        var current = self._root
        while self._nodes[current].right != -1:
            current = self._nodes[current].right
        self._splay(current)
        return self._nodes[current].key.copy()

    def successor(mut self, key: Self.T) -> Optional[Self.T]:
        """Copy the least key greater than `key`, or None if there is none.

        `key` need not be stored. Splay the last visited node.
        O(log(n+1)) amortized, O(n+1) worst case; O(1) auxiliary space.
        """
        return self._neighbor[True](key)

    def predecessor(mut self, key: Self.T) -> Optional[Self.T]:
        """Copy the greatest key less than `key`, or None if there is none.

        `key` need not be stored. Splay the last visited node.
        O(log(n+1)) amortized, O(n+1) worst case; O(1) auxiliary space.
        """
        return self._neighbor[False](key)

    def _neighbor[after: Bool](mut self, key: Self.T) -> Optional[Self.T]:
        # The last qualifying node on the search path is the closest one.
        # Splaying the end of that path pays for the whole descent.
        var found = -1
        var last = -1
        var current = self._root
        while current != -1:
            last = current
            comptime if after:
                if key < self._nodes[current].key:
                    found = current
                    current = self._nodes[current].left
                else:
                    current = self._nodes[current].right
            else:
                if self._nodes[current].key < key:
                    found = current
                    current = self._nodes[current].right
                else:
                    current = self._nodes[current].left
        if last != -1:
            self._splay(last)
        if found == -1:
            return None
        return self._nodes[found].key.copy()

    def to_list(self) -> List[Self.T]:
        """Copy ascending keys without splaying; empty yields an empty list.

        O(n) time/output, O(1) extra space. Snapshot edits do not affect self.
        """
        var result = List[Self.T](capacity=len(self))
        var current = self._root
        if current == -1:
            return result^
        while self._nodes[current].left != -1:
            current = self._nodes[current].left
        while current != -1:
            result.append(self._nodes[current].key.copy())
            if self._nodes[current].right != -1:
                current = self._nodes[current].right
                while self._nodes[current].left != -1:
                    current = self._nodes[current].left
            else:
                var parent = self._nodes[current].parent
                while parent != -1 and current == self._nodes[parent].right:
                    current = parent
                    parent = self._nodes[current].parent
                current = parent
        return result^

    def clear(mut self):
        """Destroy all keys and release storage in O(n), without recursion."""
        self._nodes = List[_Node[Self.T]]()
        self._root = -1
