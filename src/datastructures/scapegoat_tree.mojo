"""Scapegoat ordered set with partial rebuilding; see docs/scapegoat-tree.md.

Boost comparison: boost::intrusive::sgtree (see docs/references.md).
"""


from std.bit import bit_width


@fieldwise_init
struct _Node[T: Copyable & Deinitable](Copyable, Movable):
    var key: Self.T
    var parent: Int
    var left: Int
    var right: Int


struct ScapegoatTree[T: Copyable & Deinitable & Comparable](
    Copyable, Movable, Sized
):
    """Own unique keys with read-only O(log(n+1)) worst-case lookup.

    `<` must be a stable strict weak ordering; equivalent keys compare
    neither less nor greater. NaNs violate this precondition. Duplicate
    insertion preserves the stored key. Queries borrow keys and return copies;
    no handles or views escape. No invalidation or external key mutation.

    Fixed alpha=1/sqrt(2), with exact integer height thresholds. Insert/remove
    take O(log(n+1)) amortized, O(n+1) worst-case time. Nodes store only keys
    and links; rebuilds compute sizes and relink existing nodes without key
    copies. Costs assume O(1) key operations. Live storage is O(n); List
    capacity can retain the historical peak until clear. Rebuild scratch is
    O(n). Copy is O(n), move O(1), and destruction is iterative. See the
    contract for rebuilding invariants, allocation costs and proofs.
    """

    var _nodes: List[_Node[Self.T]]
    var _root: Int
    var _max_size: Int

    def __init__(out self):
        """Create an empty tree in O(1)."""
        self._nodes = List[_Node[Self.T]]()
        self._root = -1
        self._max_size = 0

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
        """Borrow key; test membership without mutation; False when empty.

        O(log(n+1)) worst-case time and O(1) auxiliary space.
        """
        return self._find(key) != -1

    def search(self, key: Self.T) -> Bool:
        """Textbook name for `__contains__`: same result and cost."""
        return key in self

    def insert(mut self, var key: Self.T) -> Bool:
        """Consume key; return True if inserted, False if already equivalent.

        Empty trees accept the key; duplicates preserve key and topology.
        O(log(n+1)) amortized time, O(n+1) worst case including List growth
        and rebuilding; O(n) worst-case temporary storage.
        """
        var parent = -1
        var current = self._root
        var left = False
        var depth = 0
        while current != -1:
            parent = current
            depth += 1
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
        if len(self) > self._max_size:
            self._max_size = len(self)
        if depth > Self._height_limit(self._max_size):
            self._repair_insertion(index)
        return True

    @staticmethod
    def _height_limit(size: Int) -> Int:
        # floor(log2(size**2)) == floor(log_{sqrt(2)}(size)). For every
        # positive 64-bit Int, widening before multiplication avoids overflow.
        if size == 0:
            return -1
        var wide = SIMD[DType.uint128, 1](size)
        return Int(bit_width(wide * wide)) - 1

    def _subtree_size(self, root: Int) -> Int:
        if root == -1:
            return 0
        # Walk only this subtree; do not cross its parent boundary.
        var boundary = self._nodes[root].parent
        var previous = boundary
        var current = root
        var count = 0
        while current != boundary:
            var next: Int
            if previous == self._nodes[current].parent:
                count += 1
                if self._nodes[current].left != -1:
                    next = self._nodes[current].left
                elif self._nodes[current].right != -1:
                    next = self._nodes[current].right
                else:
                    next = self._nodes[current].parent
            elif (
                previous == self._nodes[current].left
                and self._nodes[current].right != -1
            ):
                next = self._nodes[current].right
            else:
                next = self._nodes[current].parent
            previous = current
            current = next
        return count

    def _repair_insertion(mut self, leaf: Int):
        # Accumulate sizes by counting disjoint sibling subtrees once.
        var child = leaf
        var size = 1
        var distance = 0
        while self._nodes[child].parent != -1:
            var parent = self._nodes[child].parent
            var sibling = self._nodes[parent].left
            if sibling == child:
                sibling = self._nodes[parent].right
            size += 1 + self._subtree_size(sibling)
            distance += 1
            if distance > Self._height_limit(size):
                var whole_tree = parent == self._root
                self._rebuild(parent, size)
                if whole_tree:
                    self._max_size = len(self)
                return
            child = parent

    def _build_balanced(
        mut self, order: List[Int], begin: Int, end: Int, parent: Int
    ) -> Int:
        if begin == end:
            return -1
        # Recursion splits the sorted interval, never follows the old shape:
        # O(log(size+1)) stack depth even when rebuilding a long chain.
        var middle = begin + (end - begin) // 2
        var root = order[middle]
        var left = self._build_balanced(order, begin, middle, root)
        var right = self._build_balanced(order, middle + 1, end, root)
        self._nodes[root].parent = parent
        self._nodes[root].left = left
        self._nodes[root].right = right
        return root

    def _rebuild(mut self, root: Int, size: Int):
        # Collect indices before changing any links. Keys stay in their slots.
        var parent = self._nodes[root].parent
        var order = List[Int](capacity=size)
        var stack = List[Int]()
        var current = root
        while current != -1 or len(stack) != 0:
            while current != -1:
                stack.append(current)
                current = self._nodes[current].left
            current = stack.pop()
            order.append(current)
            current = self._nodes[current].right
        var replacement = self._build_balanced(order, 0, size, parent)
        self._replace_link(parent, root, replacement)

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
        """Borrow key; remove an equivalent key, False if absent/empty.

        Rebuild the whole tree below floor(3*max_size/4). O(log(n+1))
        amortized time, O(n+1) worst case, O(n) temporary storage. Absent
        removal changes neither topology nor the high-water size counter.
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
        if len(self) == 0:
            self._max_size = 0
        elif (
            len(self)
            < (self._max_size // 4) * 3 + (self._max_size % 4) * 3 // 4
        ):
            self._rebuild(self._root, len(self))
            self._max_size = len(self)
        return True

    def delete(mut self, key: Self.T) -> Bool:
        """Textbook name for `remove`: same result and cost."""
        return self.remove(key)

    def minimum(self) raises -> Self.T:
        """Copy the smallest key in O(log(n+1)) worst-case time; Error if empty.
        """
        if self._root == -1:
            raise Error("minimum of empty tree")
        var current = self._root
        while self._nodes[current].left != -1:
            current = self._nodes[current].left
        return self._nodes[current].key.copy()

    def maximum(self) raises -> Self.T:
        """Copy the largest key in O(log(n+1)) worst-case time; Error if empty.
        """
        if self._root == -1:
            raise Error("maximum of empty tree")
        var current = self._root
        while self._nodes[current].right != -1:
            current = self._nodes[current].right
        return self._nodes[current].key.copy()

    def successor(self, key: Self.T) -> Optional[Self.T]:
        """Copy the least key greater than `key`, or None; O(log(n+1)) worst-case time.

        `key` need not be stored. No mutation; O(1) auxiliary space.
        """
        return self._neighbor[True](key)

    def predecessor(self, key: Self.T) -> Optional[Self.T]:
        """Copy the greatest key less than `key`, or None; O(log(n+1)) worst-case time.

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
        """Copy ascending keys without mutation; empty yields an empty list.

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
        self._max_size = 0
