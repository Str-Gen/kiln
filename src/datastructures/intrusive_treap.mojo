"""Explicit-priority multisets over fixed records. See docs/intrusive-treap.md."""

from std.collections import MutSpan

from .intrusive import HookError, _END, _FREE, _position
from ._intrusive_tree import _ascending, _Hook, _SlotRange, _Tree, _TreeNode


struct TreapNode[
    K: Comparable & Movable & Deinitable,
    P: Comparable & Movable & Deinitable,
    V: Movable & Deinitable,
](_TreeNode):
    """Own a key, priority, payload and hook. Do not move while bound."""

    comptime Key = Self.K

    var key: Self.K
    """Ordering key. Keep it stable while the record is bound."""

    var priority: Self.P
    """Heap priority. Keep it stable while the record is bound."""

    var value: Self.V
    """Payload independent of the key."""

    var _hook: _Hook

    def __init__(
        out self, var key: Self.K, var priority: Self.P, var value: Self.V
    ):
        """Move in a key, priority and value, initializing the hook in O(1)."""
        self.key = key^
        self.priority = priority^
        self.value = value^
        self._hook = _Hook(_FREE, _END, _END, 0)

    def _link(ref self) -> ref[self] _Hook:
        return self._hook

    def _key(ref self) -> ref[self] Self.Key:
        return self.key

    def bound(self) -> Bool:
        """Return whether an index has claimed this slot, in O(1)."""
        return self._hook.parent != _FREE

    def linked(self) -> Bool:
        """Return whether the record is in the tree, in O(1)."""
        return self._hook.measure != 0


struct IntrusiveTreap[
    K: Comparable & Movable & Deinitable,
    P: Comparable & Movable & Deinitable,
    V: Movable & Deinitable,
    o: MutOrigin,
    less: def(K, K) thin -> Bool = _ascending[K],
    earlier: def(P, P) thin -> Bool = _ascending[P],
](Movable, Sized):
    """Borrow a fixed record span exclusively, without allocating nodes.

    Indices refer to slots in this span. Keep keys, priorities, storage
    and both strict weak orderings stable. No operation relocates records.
    An invalid index raises HookError.invalid_index before any change.
    Query costs use h for tree height and assume O(1) comparisons.
    """

    var _tree: _Tree[TreapNode[Self.K, Self.P, Self.V], Self.o, Self.less]

    def __init__(
        out self, records: MutSpan[TreapNode[Self.K, Self.P, Self.V], Self.o]
    ) raises HookError:
        """Claim all slots in O(1 + capacity) time and O(1) space.

        Accept an empty span. Reject any overlap before claiming slots.
        Dropping the view releases all slots with the same costs.
        """
        self._tree = {records}

    def __len__(self) -> Int:
        """Return linked count in O(1), initially zero."""
        return self._tree.size

    def capacity(self) -> Int:
        """Return the number of slots in O(1), including detached records."""
        return len(self._tree.nodes)

    def linked(self, i: Int) raises HookError -> Bool:
        """Test membership of slot i in O(1)."""
        self._tree.check(i)
        return self._tree.nodes[i].linked()

    def key(self, i: Int) raises HookError -> ref[ImmOrigin(Self.o)] Self.K:
        """Borrow a read-only key in O(1), even for a detached record."""
        self._tree.check(i)
        return self._tree.nodes[i].key

    def priority(
        self, i: Int
    ) raises HookError -> ref[ImmOrigin(Self.o)] Self.P:
        """Borrow a read-only priority even when detached, in O(1)."""
        self._tree.check(i)
        return self._tree.nodes[i].priority

    def value(self, i: Int) raises HookError -> ref[Self.o] Self.V:
        """Borrow the payload in O(1), even for a detached record."""
        self._tree.check(i)
        return self._tree.nodes[i].value

    def root(self) -> Optional[Int]:
        """Return the top-priority slot or None when empty in O(1)."""
        return _position(self._tree.root)

    @inline(.always)
    def _refresh(mut self, i: Int):
        var link = self._tree.nodes[i]._hook
        self._tree.nodes[i]._hook.measure = (
            1 + self._tree.measure(link.left) + self._tree.measure(link.right)
        )

    @inline(.always)
    def _rotate[left: Bool](mut self, i: Int):
        var pivot = self._tree.rotate[left](i)
        self._refresh(i)
        self._refresh(pivot)

    def insert(mut self, i: Int) raises HookError:
        """Link i after equivalent keys. Promote only on strict priority.

        The first member becomes the root. Reject linked slots with
        already_linked. Invalidate ranges. O(1 + height) comparisons
        and time for constant-cost comparisons, O(1) scratch. Height
        can be linear. See docs/intrusive-treap.md for expected costs.
        """
        var parent = self._tree.insert_leaf(i)
        while parent != _END and Self.earlier(
            self._tree.nodes[i].priority, self._tree.nodes[parent].priority
        ):
            if self._tree.nodes[parent]._hook.right == i:
                self._rotate[True](parent)
            else:
                self._rotate[False](parent)
            parent = self._tree.nodes[i]._hook.parent

        # The promoted subtree now has its final size. All remaining
        # ancestors have exactly one new descendant.
        while parent != _END:
            self._tree.nodes[parent]._hook.measure += 1
            parent = self._tree.nodes[parent]._hook.parent

    def first(self) -> Optional[Int]:
        """Return the first slot or None when empty in O(1 + h) time."""
        return _position(self._tree.extreme[False](self._tree.root))

    def last(self) -> Optional[Int]:
        """Return the last slot or None when empty in O(1 + h) time."""
        return _position(self._tree.extreme[True](self._tree.root))

    def after(self, i: Int) raises HookError -> Optional[Int]:
        """Return the next slot or None at the end in O(1 + h) time.

        Require a linked slot. A detached slot raises wrong_owner.
        """
        if not self.linked(i):
            raise HookError.wrong_owner
        return _position(self._tree.step[True](i))

    def before(self, i: Int) raises HookError -> Optional[Int]:
        """Return the preceding slot or None at the start. See after."""
        if not self.linked(i):
            raise HookError.wrong_owner
        return _position(self._tree.step[False](i))

    def lower_bound(self, key: Self.K) -> Optional[Int]:
        """First slot not ordered before key, or None if absent or empty.

        Borrow key for this query only. O(1 + h) time and comparisons
        with constant-time comparison. O(1) scratch.
        """
        return _position(self._tree.bound[False](key))

    def upper_bound(self, key: Self.K) -> Optional[Int]:
        """First slot strictly after key in the order. See lower_bound."""
        return _position(self._tree.bound[True](key))

    def equal_range(
        self, key: Self.K
    ) -> _SlotRange[
        TreapNode[Self.K, Self.P, Self.V],
        Self.o,
        Self.less,
        origin_of(self),
        origin_of(self)._get_owned_interior["links"],
    ]:
        """Borrow equivalent slots in insertion order, empty on a miss.

        No retained key. End the borrow before editing or moving the tree.
        O(1 + h) comparisons to find the bounds and O(1 + h + k)
        time including k results for O(1) comparisons. O(1) scratch.
        """
        return {
            Pointer(to=self._tree),
            self._tree.bound[False](key),
            self._tree.bound[True](key),
        }

    def between(
        self, lo: Self.K, hi: Self.K
    ) -> _SlotRange[
        TreapNode[Self.K, Self.P, Self.V],
        Self.o,
        Self.less,
        origin_of(self),
        origin_of(self)._get_owned_interior["links"],
    ]:
        """Borrow slots in [lo, hi). Reversed and equal bounds give none.

        End this borrow before editing or moving the tree. Retain neither
        key. O(1 + h + k) time including k results, O(1) scratch.
        """
        if not Self.less(lo, hi):
            return {Pointer(to=self._tree), _END, _END}
        return {
            Pointer(to=self._tree),
            self._tree.bound[False](lo),
            self._tree.bound[False](hi),
        }

    def _offset(self, slot: Int) -> Int:
        if slot == _END:
            return len(self)
        var i = slot
        var position = self._tree.measure(self._tree.nodes[i]._hook.left)
        var parent = self._tree.nodes[i]._hook.parent
        while parent != _END:
            var link = self._tree.nodes[parent]._hook
            if link.right == i:
                position += 1 + self._tree.measure(link.left)
            i = parent
            parent = link.parent
        return position

    def rank(self, i: Int) raises HookError -> Int:
        """Return the zero-based rank of a linked slot in O(1 + h).

        A detached slot raises wrong_owner even in an empty tree.
        """
        if not self.linked(i):
            raise HookError.wrong_owner
        return self._offset(i)

    def nth(self, rank: Int) -> Optional[Int]:
        """Select by zero-based rank in O(1 + h), None outside the tree."""
        if rank < 0 or rank >= len(self):
            return None
        var i = self._tree.root
        var remaining = rank
        while True:
            var link = self._tree.nodes[i]._hook
            var left = self._tree.measure(link.left)
            if remaining == left:
                return i
            if remaining < left:
                i = link.left
            else:
                remaining -= left + 1
                i = link.right

    def count(self, key: Self.K) -> Int:
        """Count equivalent slots in O(1 + h), zero for an absent key."""
        return self._offset(self._tree.bound[True](key)) - self._offset(
            self._tree.bound[False](key)
        )

    def unlink(mut self, i: Int) raises HookError -> Optional[Int]:
        """Detach exactly slot i. Return its successor or None at the end.

        A detached slot raises wrong_owner even in an empty tree.
        Keep claims and payloads and invalidate ranges. No key comparison.
        O(1 + h) time with constant scratch even on a chain.
        """
        if not self.linked(i):
            raise HookError.wrong_owner
        var successor = self._tree.step[True](i)
        var link = self._tree.nodes[i]._hook
        while link.left != _END and link.right != _END:
            # Merge by promoting the earlier child. On a tie promote
            # the right one, matching Boost.Intrusive treap erasure.
            if Self.earlier(
                self._tree.nodes[link.left].priority,
                self._tree.nodes[link.right].priority,
            ):
                self._rotate[False](i)
            else:
                self._rotate[True](i)
            link = self._tree.nodes[i]._hook

        var child = link.left if link.left != _END else link.right
        self._tree.replace(i, child)
        self._tree.nodes[i]._hook = _Hook(_END, _END, _END, 0)
        self._tree.size -= 1
        var parent = link.parent
        while parent != _END:
            self._tree.nodes[parent]._hook.measure -= 1
            parent = self._tree.nodes[parent]._hook.parent
        return _position(successor)

    def clear(mut self):
        """Detach all slots, preserving bindings and invalidating ranges.

        Empty is a no-op. Visit only linked slots in O(1 + n) time and
        O(1) space without comparing keys or touching payloads.
        """
        self._tree.clear()
