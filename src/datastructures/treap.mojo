"""Owning iterative treap; see docs/treap.md for contracts and proofs."""


def _treap_priority(state: UInt64) -> UInt64:
    # SplitMix64 finalizer; unsigned operations wrap modulo 2**64.
    var value = (state ^ (state >> 30)) * UInt64(0xBF58476D1CE4E5B9)
    value = (value ^ (value >> 27)) * UInt64(0x94D049BB133111EB)
    return value ^ (value >> 31)


@fieldwise_init
struct _Node[T: Copyable & Deinitable](Copyable, Movable):
    var key: Self.T
    var priority: UInt64
    var parent: Int
    var left: Int
    var right: Int


struct Treap[
    T: Copyable & Deinitable & Comparable,
    priority: def(UInt64) thin -> UInt64 = _treap_priority,
](Copyable, Movable, Sized):
    """Own unique keys with BST order and a min-heap of (priority, key).

    `<` must be a pure strict weak ordering. Equivalent keys preserve the first
    value. The priority function must be pure, total and constant-time for the
    stated bounds. No references/handles escape; queries return owned copies.
    Seeded priorities are deterministic, not a worst-case balance guarantee.
    Operations cost O(h+1), worst-case O(n+1); expected O(log(n+1)) requires
    independent random priority ranks and inputs independent of those ranks.
    Insertion additionally has amortized O(1) buffer growth, O(n) on a growth.
    Storage O(C+1) for retained capacity C; copy O(C+n+1), move O(1), destruction
    O(n+1). All algorithms/destruction are iterative; costs assume O(1) element
    operations and exclude allocator latency. See docs/treap.md.
    """

    var _nodes: List[_Node[Self.T]]
    var _root: Int
    var _state: UInt64

    def __init__(out self, seed: UInt64 = 0):
        """Create empty in O(1); all 64-bit seeds are valid, including zero."""
        self._nodes = List[_Node[Self.T]]()
        self._root = -1
        self._state = seed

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
        """Test membership without mutation, O(h+1) time; False if empty."""
        return self._find(key) != -1

    def search(self, key: Self.T) -> Bool:
        """Textbook name for `__contains__`: same result and cost."""
        return key in self

    def insert(mut self, var key: Self.T) -> Bool:
        """Consume key; return True if inserted, False if already equivalent.

        Search/rotations cost O(h+1). Appending is amortized O(1), but an individual
        growth can move O(n) nodes. Duplicates preserve the old key and RNG
        state. Inserting into an empty tree succeeds.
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
        self._state += UInt64(0x9E3779B97F4A7C15)
        self._nodes.append(
            _Node[Self.T](key^, Self.priority(self._state), parent, -1, -1)
        )
        if parent == -1:
            self._root = index
        elif left:
            self._nodes[parent].left = index
        else:
            self._nodes[parent].right = index
        while self._nodes[index].parent != -1:
            if not self._precedes(index, self._nodes[index].parent):
                break
            self._rotate_up(index)
        return True

    def _precedes(self, a: Int, b: Int) -> Bool:
        if self._nodes[a].priority != self._nodes[b].priority:
            return self._nodes[a].priority < self._nodes[b].priority
        return self._nodes[a].key < self._nodes[b].key

    def _rotate_up(mut self, child: Int):
        var parent = self._nodes[child].parent
        var grandparent = self._nodes[parent].parent
        var middle: Int
        if self._nodes[parent].left == child:
            middle = self._nodes[child].right
            self._nodes[parent].left = middle
            self._nodes[child].right = parent
        else:
            middle = self._nodes[child].left
            self._nodes[parent].right = middle
            self._nodes[child].left = parent
        if middle != -1:
            self._nodes[middle].parent = parent
        self._replace_link(grandparent, parent, child)
        self._nodes[parent].parent = child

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
        """Destroy equivalent key; False if absent/empty, True if removed.

        O(h+1) time, O(1) auxiliary space; retain capacity and RNG state.
        Rotate the earlier-priority child up until the victim becomes a leaf.
        """
        var victim = self._find(key)
        if victim == -1:
            return False
        while True:
            var left = self._nodes[victim].left
            var right = self._nodes[victim].right
            if left == -1 and right == -1:
                break
            var child = right
            if right == -1 or (left != -1 and self._precedes(left, right)):
                child = left
            self._rotate_up(child)
        self._replace_link(self._nodes[victim].parent, victim, -1)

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
        """Copy the smallest key in O(h+1); raise Error when empty."""
        if self._root == -1:
            raise Error("minimum of empty tree")
        var current = self._root
        while self._nodes[current].left != -1:
            current = self._nodes[current].left
        return self._nodes[current].key.copy()

    def maximum(self) raises -> Self.T:
        """Copy the largest key in O(h+1); raise Error when empty."""
        if self._root == -1:
            raise Error("maximum of empty tree")
        var current = self._root
        while self._nodes[current].right != -1:
            current = self._nodes[current].right
        return self._nodes[current].key.copy()

    def successor(self, key: Self.T) -> Optional[Self.T]:
        """Copy the least key greater than `key`, or None; O(h+1) time.

        `key` need not be stored. No mutation; O(1) auxiliary space.
        """
        return self._neighbor[True](key)

    def predecessor(self, key: Self.T) -> Optional[Self.T]:
        """Copy the greatest key less than `key`, or None; O(h+1) time.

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
        """Copy keys in ascending order: O(n+1) time/output, O(1) extra space.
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
        """Destroy keys/release storage in O(n+1); retain RNG state; empty is valid.
        """
        self._nodes = List[_Node[Self.T]]()
        self._root = -1
