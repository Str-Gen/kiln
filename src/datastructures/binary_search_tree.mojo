"""Unbalanced ordered set; CLRS, fourth edition, Chapter 12.

Boost comparison: boost::intrusive::bstree (see docs/references.md).
"""


@fieldwise_init
struct _Node[T: Copyable & Deinitable](Copyable, Movable):
    var key: Self.T
    var parent: Int
    var left: Int
    var right: Int


struct BinarySearchTree[T: Copyable & Deinitable & Comparable](
    Copyable, Movable, Sized
):
    """Own unique keys ordered by `<`, without balancing.

    `<` must remain a strict weak ordering; equivalent keys compare neither
    less nor greater. NaN-like unordered keys violate this precondition.
    Keys cannot be mutated through the tree. Returned keys/lists are copies.

    Nodes occupy a dense List with integer links; -1 denotes a missing link.
    Deletion compacts one slot and repairs its links. No node handles escape.
    Live storage is O(n); allocated capacity can retain the historical peak.
    All algorithms and destruction are iterative. Costs assume O(1) key
    comparison/copy/move/destruction. See docs/binary-search-tree.md.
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

    def _find(self, key: Self.T) -> Int:
        var current = self._root
        while current != -1:
            if key < self._nodes[current].key:
                current = self._nodes[current].left
            elif self._nodes[current].key < key:
                current = self._nodes[current].right
            else:
                return current
        return -1

    def __contains__(self, key: Self.T) -> Bool:
        """Test membership in O(h) time, O(1) auxiliary space."""
        return self._find(key) != -1

    def search(self, key: Self.T) -> Bool:
        """Textbook name for `__contains__`: same result and cost."""
        return key in self

    def insert(mut self, var key: Self.T) -> Bool:
        """Consume key; return True if inserted, False if already equivalent.

        Search costs O(h). Appending is amortized O(1), but an individual
        growth can move O(n) nodes. Duplicate insertion preserves the old key.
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
                return False
        var index = len(self._nodes)
        self._nodes.append(_Node[Self.T](key^, parent, -1, -1))
        if parent == -1:
            self._root = index
        elif left:
            self._nodes[parent].left = index
        else:
            self._nodes[parent].right = index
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
        """Remove an equivalent key; return False if absent. O(h) time.

        With two children, replace the key by its in-order successor and
        unlink that successor. Uses O(1) auxiliary space, preserves ordering.
        """
        var victim = self._find(key)
        if victim == -1:
            return False
        if self._nodes[victim].left != -1 and self._nodes[victim].right != -1:
            var successor = self._nodes[victim].right
            while self._nodes[successor].left != -1:
                successor = self._nodes[successor].left
            var replacement = self._nodes[successor].key.copy()
            self._nodes[victim].key = replacement^
            victim = successor
        var child = self._nodes[victim].left
        if child == -1:
            child = self._nodes[victim].right
        var parent = self._nodes[victim].parent
        self._replace_link(parent, victim, child)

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

    def minimum(self) raises -> Self.T:
        """Copy the smallest key in O(h); raise Error when empty."""
        if self._root == -1:
            raise Error("minimum of empty tree")
        var current = self._root
        while self._nodes[current].left != -1:
            current = self._nodes[current].left
        return self._nodes[current].key.copy()

    def maximum(self) raises -> Self.T:
        """Copy the largest key in O(h); raise Error when empty."""
        if self._root == -1:
            raise Error("maximum of empty tree")
        var current = self._root
        while self._nodes[current].right != -1:
            current = self._nodes[current].right
        return self._nodes[current].key.copy()

    def successor(self, key: Self.T) -> Optional[Self.T]:
        """Copy the least key greater than `key`, or None; O(h) time.

        `key` need not be stored. No mutation; O(1) auxiliary space.
        """
        return self._neighbor[True](key)

    def predecessor(self, key: Self.T) -> Optional[Self.T]:
        """Copy the greatest key less than `key`, or None; O(h) time.

        `key` need not be stored. No mutation; O(1) auxiliary space.
        """
        return self._neighbor[False](key)

    def _neighbor[after: Bool](self, key: Self.T) -> Optional[Self.T]:
        # The last qualifying node on the search path is the closest one.
        var found = -1
        var current = self._root
        while current != -1:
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
        if found == -1:
            return None
        return self._nodes[found].key.copy()

    def to_list(self) -> List[Self.T]:
        """Copy keys in ascending order: O(n) time/output, O(1) extra space."""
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
