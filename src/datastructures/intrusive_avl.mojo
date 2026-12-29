"""A balanced multiset over fixed records. See docs/intrusive-avl.md."""

from std.collections import MutSpan

from .intrusive import HookError, _END, _FREE


def _ascending[K: Comparable](a: K, b: K) -> Bool:
    return a < b


# A bound detached hook has height zero. A linked root has no parent.
@fieldwise_init
struct _Hook(ImplicitlyCopyable):
    var parent: Int
    var left: Int
    var right: Int
    var height: Int


struct AVLNode[K: Comparable & Movable & Deinitable, V: Movable & Deinitable](
    Movable
):
    """Own a key, payload and constant-size hook. Do not move while bound."""

    var key: Self.K
    """Ordering key. Keep it stable while the record is bound."""

    var value: Self.V
    """Payload independent of the key."""

    var _hook: _Hook

    def __init__(out self, var key: Self.K, var value: Self.V):
        """Move in a key and value, initializing the hook in O(1)."""
        self.key = key^
        self.value = value^
        self._hook = _Hook(_FREE, _END, _END, 0)

    def bound(self) -> Bool:
        """Return whether an index has claimed this slot, in O(1)."""
        return self._hook.parent != _FREE

    def linked(self) -> Bool:
        """Return whether the record is in the tree, in O(1)."""
        return self._hook.height != 0


struct IntrusiveAVL[
    K: Comparable & Movable & Deinitable,
    V: Movable & Deinitable,
    o: MutOrigin,
    less: def(K, K) thin -> Bool = _ascending[K],
](Movable, Sized):
    """Borrow a fixed record span exclusively, without allocating nodes.

    Indices refer to slots in this span. Keep keys, storage and the strict
    weak ordering stable. No operation relocates keys or payloads. An
    invalid index raises HookError.invalid_index before any change.
    """

    var _nodes: MutSpan[AVLNode[Self.K, Self.V], Self.o]
    var _root: Int
    var _size: Int

    def __init__(
        out self, records: MutSpan[AVLNode[Self.K, Self.V], Self.o]
    ) raises HookError:
        """Claim all slots in O(1 + capacity) time and O(1) space.

        Accept an empty span. Reject any overlap before claiming slots.
        Dropping the view releases all slots with the same costs.
        """
        for i in range(len(records)):
            if records[i].bound():
                raise HookError.already_bound
        self._nodes = records
        self._root = _END
        self._size = 0
        for i in range(len(self._nodes)):
            self._nodes[i]._hook.parent = _END

    def __init__(out self, *, deinit move: Self):
        """Transfer all claims and tree state in O(1)."""
        self._nodes = move._nodes
        self._root = move._root
        self._size = move._size

    def __deinit__(deinit self):
        for i in range(len(self._nodes)):
            self._nodes[i]._hook = _Hook(_FREE, _END, _END, 0)

    def __len__(self) -> Int:
        """Return linked count in O(1), initially zero."""
        return self._size

    def capacity(self) -> Int:
        """Return the number of slots in O(1), including detached records."""
        return len(self._nodes)

    def _index(self, i: Int) raises HookError:
        if i < 0 or i >= len(self._nodes):
            raise HookError.invalid_index

    def linked(self, i: Int) raises HookError -> Bool:
        """Test membership of slot i in O(1)."""
        self._index(i)
        return self._nodes[i].linked()

    def key(self, i: Int) raises HookError -> ref[ImmOrigin(Self.o)] Self.K:
        """Borrow a read-only key in O(1), even for a detached record."""
        self._index(i)
        return self._nodes[i].key

    def value(self, i: Int) raises HookError -> ref[Self.o] Self.V:
        """Borrow the payload in O(1), even for a detached record."""
        self._index(i)
        return self._nodes[i].value
