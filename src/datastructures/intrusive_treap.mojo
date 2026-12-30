"""Explicit-priority multisets over fixed records. See docs/intrusive-treap.md."""

from std.collections import MutSpan

from .intrusive import HookError, _END, _FREE, _position
from ._intrusive_tree import _ascending, _Hook, _Tree, _TreeNode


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
