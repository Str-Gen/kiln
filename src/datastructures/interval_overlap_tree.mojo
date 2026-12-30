"""Owning closed-interval red-black tree; CLRS fourth edition §17.3.

See docs/interval-overlap-tree.md for ID, ownership and complexity contracts.
"""

from std.memory import OwnedPointer
from std.origin import MutUntrackedOrigin
from std.sys import size_of
from std.os import abort
from .order_statistic_tree import OrderStatisticTree

comptime _Link = Optional[Pointer[NoneType, MutUntrackedOrigin]]


@fieldwise_init
struct IntervalRecord[T: Copyable & Deinitable & Comparable](
    Comparable, Copyable, Movable
):
    """Independent closed-interval record; ordered by (low, id), not high."""

    var id: Int
    var low: Self.T
    var high: Self.T

    def __lt__(self, other: Self) -> Bool:
        if self.low < other.low:
            return True
        if other.low < self.low:
            return False
        return self.id < other.id

    def __eq__(self, other: Self) -> Bool:
        return (
            self.id == other.id
            and self.low == other.low
            and self.high == other.high
        )


@fieldwise_init
struct _IDEntry[T: Copyable & Deinitable](Comparable, Copyable, Movable):
    var id: Int
    var low: Optional[Self.T]

    def __lt__(self, other: Self) -> Bool:
        return self.id < other.id

    def __eq__(self, other: Self) -> Bool:
        return self.id == other.id


@fieldwise_init
struct _IntervalNode[T: Copyable & Deinitable & Comparable](Movable):
    var key: IntervalRecord[Self.T]
    var parent: _Link
    var left: _Link
    var right: _Link
    var red: Bool
    var max_high: Self.T


struct IntervalOverlapTree[T: Copyable & Deinitable & Comparable](
    Copyable, Movable, Sized
):
    """Record-preserving closed intervals with never-reused tree-local IDs.

    Endpoints require a stable total order and independent copy semantics.
    Insert/remove/find-any are worst-case O(log(n+1)) under constant-cost
    endpoint operations and fixed-size allocation. Two balanced trees take
    O(n) storage. Returned records are copies; no pointer escapes.
    """

    var _root: _Link
    var _size: Int
    var _next_id: Int
    var _ids: OrderStatisticTree[_IDEntry[Self.T]]

    def __init__(out self):
        """Construct an empty tree in O(1)."""
        self._root = None
        self._size = 0
        self._next_id = 0
        self._ids = OrderStatisticTree[_IDEntry[Self.T]]()

    def __init__(out self, *, copy: Self):
        """Copy all nodes and colors independently in O(n) time."""
        self._root = copy._clone(copy._root, None)
        self._size = copy._size
        self._next_id = copy._next_id
        self._ids = copy._ids.copy()

    def __init__(out self, *, deinit move: Self):
        """Transfer exclusive ownership in O(1)."""
        self._root = move._root
        self._size = move._size
        self._next_id = move._next_id
        self._ids = move._ids^

    def __deinit__(deinit self):
        self.clear()

    def _node(
        self, link: _Link
    ) -> Pointer[_IntervalNode[Self.T], MutUntrackedOrigin]:
        # Every non-null link points to a live _IntervalNode[Self.T] owned by this
        # tree (or to a node under construction during cloning).
        return link.value().unsafe_bitcast[_IntervalNode[Self.T]]()

    def _allocate(
        self, var key: IntervalRecord[Self.T], parent: _Link, red: Bool
    ) -> _Link:
        var maximum = key.high.copy()
        var owner = OwnedPointer(
            _IntervalNode[Self.T](key^, parent, None, None, red, maximum^)
        )
        var allocation = owner^.unsafe_take_allocation()
        # Transfer ownership into the tree graph. _destroy reverses this once
        # the node has been unlinked; pointers are never independently freed.
        return _Link(allocation^.unsafe_leak().unsafe_bitcast[NoneType]())

    def _destroy(self, link: _Link):
        # The allocation originated in OwnedPointer and contains exactly one
        # initialized node. Reconstruct its owner to destroy key and storage.
        _ = OwnedPointer[_IntervalNode[Self.T]](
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
        """Return live interval count in O(1)."""
        return self._size

    def _recompute(self, link: _Link):
        var node = self._node(link)
        var maximum = node[].key.high.copy()
        var left = node[].left
        var right = node[].right
        if left and maximum < self._node(left)[].max_high:
            maximum = self._node(left)[].max_high.copy()
        if right and maximum < self._node(right)[].max_high:
            maximum = self._node(right)[].max_high.copy()
        node[].max_high = maximum^

    def _repair_maxima(self, var current: _Link):
        while current:
            self._recompute(current)
            current = self._node(current)[].parent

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
        self._recompute(root)
        self._recompute(pivot)

    def _find(self, key: IntervalRecord[Self.T]) -> _Link:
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

    def insert(mut self, low: Self.T, high: Self.T) raises -> Int:
        """Copy valid [low,high], returning a fresh ID; duplicates stay distinct.

        Worst-case O(log(n+1)), including the balanced ID index. Invalid
        endpoints or exhausted IDs raise before mutation; inputs are borrowed.
        """
        Self._check_interval(low, high)
        comptime MAX_INT = ((1 << (size_of[Int]() * 8 - 2)) - 1) * 2 + 1
        if self._next_id == MAX_INT:
            raise Error("interval record IDs exhausted")
        var id = self._next_id
        var key = IntervalRecord[Self.T](id, low.copy(), high.copy())
        var parent: _Link = None
        var current = self._root
        var right = False
        while current:
            parent = current
            right = not (key < self._node(current)[].key)
            current = self._child(current, right)
        _ = self._ids.insert(_IDEntry[Self.T](id, Optional[Self.T](low.copy())))
        var added = self._allocate(key^, parent, True)
        if parent:
            self._set_child(parent, right, added)
        else:
            self._root = added
        self._size += 1
        self._next_id += 1
        self._repair_maxima(parent)
        self._insert_fix(added)
        return id

    @staticmethod
    def _check_interval(low: Self.T, high: Self.T) raises:
        if high < low:
            raise Error("interval requires low <= high")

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

    def remove(mut self, id: Int) -> Bool:
        """Remove exactly ID in O(log(n+1)); invalid/absent IDs return False.

        IDs are local to this tree/copy and never reused, even after clear.
        """
        if id < 0 or id >= self._next_id:
            return False
        var query = _IDEntry[Self.T](id, None)
        var rank = self._ids.rank(query)
        if rank == len(self._ids):
            return False
        # select cannot fail: rank is nonnegative and strictly below length.
        var entry: _IDEntry[Self.T]
        try:
            entry = self._ids.select(rank)
        except:
            abort("invalid interval ID index")
        if entry.id != id:
            return False
        var low = entry.low.value().copy()
        var key = IntervalRecord[Self.T](id, low.copy(), low^)
        var victim = self._find(key)
        _ = self._ids.remove(query)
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
        # This path also reaches a victim whose record was replaced.
        self._repair_maxima(parent)
        if not was_red:
            self._delete_fix(child, parent)
        self._destroy(victim)
        self._size -= 1
        return True

    def delete(mut self, id: Int) -> Bool:
        """Textbook name for `remove`: same result and cost."""
        return self.remove(id)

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

    def find_any_overlap(
        self, low: Self.T, high: Self.T
    ) raises -> Optional[IntervalRecord[Self.T]]:
        """Copy one closed-overlap witness, or None; O(log(n+1)) worst-case.

        Invalid query raises, even on an empty tree. Witness choice is not
        specified. No mutation; empty trees return None for valid queries.
        """
        Self._check_interval(low, high)
        var current = self._root
        while current:
            var node = self._node(current)
            if not (node[].key.high < low) and not (high < node[].key.low):
                return Optional[IntervalRecord[Self.T]](node[].key.copy())
            if node[].left and not (self._node(node[].left)[].max_high < low):
                current = node[].left
            else:
                current = node[].right
        return None

    def search_overlap(
        self, low: Self.T, high: Self.T
    ) raises -> Optional[IntervalRecord[Self.T]]:
        """CLRS INTERVAL-SEARCH; same contract and cost as find_any_overlap."""
        return self.find_any_overlap(low, high)

    def _reaches(self, link: _Link, low: Self.T) -> Bool:
        # Whether some interval in this subtree ends at or after low.
        return Bool(link) and not (self._node(link)[].max_high < low)

    def all_overlaps(
        self, low: Self.T, high: Self.T
    ) raises -> List[IntervalRecord[Self.T]]:
        """Copy all k witnesses ordered by (low,ID).

        O(min(n, (k+1) log(n+1))) worst-case time, O(k) output and O(1)
        traversal space. Invalid queries raise; empty returns an empty list.
        """
        Self._check_interval(low, high)
        var result = List[IntervalRecord[Self.T]]()
        var current = self._root
        if not self._reaches(current, low):
            return result^
        while self._reaches(self._child(current, False), low):
            current = self._child(current, False)
        # In-order walk over the subtrees that reach low. Records come in
        # ascending low, so the first one past high ends the search.
        while current:
            var node = self._node(current)
            if high < node[].key.low:
                break
            if not (node[].key.high < low):
                result.append(node[].key.copy())
            if self._reaches(node[].right, low):
                current = node[].right
                while self._reaches(self._child(current, False), low):
                    current = self._child(current, False)
            else:
                var parent = node[].parent
                while parent and current == self._child(parent, True):
                    current = parent
                    parent = self._node(parent)[].parent
                current = parent
        return result^

    def clear(mut self):
        """Release both trees in O(n+1), O(1) auxiliary space; retain ID counter.

        Empty is a no-op. Returned copies remain valid. IDs are not reused.
        """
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
        self._ids.clear()
