"""A balanced multiset over fixed records. See docs/intrusive-avl.md."""

from std.collections import MutSpan
from std.iter import Iterator, StopIteration

from .intrusive import HookError, _END, _FREE, _position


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

    def _height(self, i: Int) -> Int:
        return 0 if i == _END else self._nodes[i]._hook.height

    def height(self) -> Int:
        """Return the number of levels in O(1), zero when empty."""
        return self._height(self._root)

    @inline(.always)
    def _child[right: Bool](self, i: Int) -> Int:
        comptime if right:
            return self._nodes[i]._hook.right
        else:
            return self._nodes[i]._hook.left

    @inline(.always)
    def _attach[right: Bool](mut self, parent: Int, child: Int):
        comptime if right:
            self._nodes[parent]._hook.right = child
        else:
            self._nodes[parent]._hook.left = child
        if child != _END:
            self._nodes[child]._hook.parent = parent

    def _replace(mut self, previous: Int, new: Int):
        var parent = self._nodes[previous]._hook.parent
        if parent == _END:
            self._root = new
            if new != _END:
                self._nodes[new]._hook.parent = _END
        elif self._nodes[parent]._hook.left == previous:
            self._attach[False](parent, new)
        else:
            self._attach[True](parent, new)

    def _refresh(mut self, i: Int):
        var left = self._height(self._nodes[i]._hook.left)
        var right = self._height(self._nodes[i]._hook.right)
        self._nodes[i]._hook.height = 1 + max(left, right)

    def _balance(self, i: Int) -> Int:
        return self._height(self._nodes[i]._hook.left) - self._height(
            self._nodes[i]._hook.right
        )

    def _rotate[left: Bool](mut self, i: Int) -> Int:
        # A left rotation promotes the right child. The inside subtree
        # changes parent but stays between the same two records in order.
        var pivot = self._child[left](i)
        var inside = self._child[not left](pivot)
        self._replace(i, pivot)
        self._attach[left](i, inside)
        self._attach[not left](pivot, i)
        self._refresh(i)
        self._refresh(pivot)
        return pivot

    def _repair(mut self, start: Int):
        var i = start
        while i != _END:
            var link = self._nodes[i]._hook
            var left = self._height(link.left)
            var right = self._height(link.right)
            if left - right > 1:
                if self._balance(link.left) < 0:
                    _ = self._rotate[True](link.left)
                i = self._rotate[False](i)
            elif right - left > 1:
                if self._balance(link.right) > 0:
                    _ = self._rotate[False](link.right)
                i = self._rotate[True](i)
            else:
                var height = 1 + max(left, right)
                if height == link.height:
                    return
                self._nodes[i]._hook.height = height
                i = link.parent
                continue
            # A rotation can also restore the previous height. No
            # ancestor can detect a change below a subtree of equal height.
            if self._nodes[i]._hook.height == link.height:
                return
            i = link.parent

    def insert(mut self, i: Int) raises HookError:
        """Link slot i after equivalent keys, without moving any record.

        Reject a linked slot with already_linked. Works on an empty tree.
        Worst-case O(log(n+2)) comparisons and time for n linked slots
        with constant-time comparisons. Use O(1) scratch.
        """
        if self.linked(i):
            raise HookError.already_linked
        var parent = _END
        var here = self._root
        var left = False
        while here != _END:
            parent = here
            left = Self.less(self._nodes[i].key, self._nodes[here].key)
            here = self._child[False](here) if left else self._child[True](here)
        self._nodes[i]._hook = _Hook(parent, _END, _END, 1)
        if parent == _END:
            self._root = i
        elif left:
            self._nodes[parent]._hook.left = i
        else:
            self._nodes[parent]._hook.right = i
        self._size += 1
        self._repair(parent)

    def _extreme[last: Bool](self, start: Int) -> Int:
        var i = start
        while i != _END:
            var child = self._child[last](i)
            if child == _END:
                break
            i = child
        return i

    def first(self) -> Optional[Int]:
        """Return the first slot or None when empty in O(log(n+2)) time."""
        return _position(self._extreme[False](self._root))

    def last(self) -> Optional[Int]:
        """Return the last slot or None when empty in O(log(n+2)) time."""
        return _position(self._extreme[True](self._root))

    def _step[forward: Bool](self, start: Int) -> Int:
        var child = self._child[forward](start)
        if child != _END:
            return self._extreme[not forward](child)
        var i = start
        var parent = self._nodes[i]._hook.parent
        while parent != _END and i == self._child[forward](parent):
            i = parent
            parent = self._nodes[i]._hook.parent
        return parent

    def after(self, i: Int) raises HookError -> Optional[Int]:
        """Return the next slot or None at the end in O(log(n+2)) time.

        Require a linked slot. A detached slot raises wrong_owner.
        """
        if not self.linked(i):
            raise HookError.wrong_owner
        return _position(self._step[True](i))

    def before(self, i: Int) raises HookError -> Optional[Int]:
        """Return the preceding slot or None at the start. See after."""
        if not self.linked(i):
            raise HookError.wrong_owner
        return _position(self._step[False](i))

    def _bound[upper: Bool](self, key: Self.K) -> Int:
        var candidate = _END
        var here = self._root
        while here != _END:
            var qualifies: Bool
            comptime if upper:
                qualifies = Self.less(key, self._nodes[here].key)
            else:
                qualifies = not Self.less(self._nodes[here].key, key)
            if qualifies:
                candidate = here
                here = self._nodes[here]._hook.left
            else:
                here = self._nodes[here]._hook.right
        return candidate

    def lower_bound(self, key: Self.K) -> Optional[Int]:
        """First slot not ordered before key, or None if absent or empty.

        Borrow key for this query only. O(log(n+2)) time and comparisons
        with constant-time comparison. O(1) scratch.
        """
        return _position(self._bound[False](key))

    def upper_bound(self, key: Self.K) -> Optional[Int]:
        """First slot strictly after key in the order. See lower_bound."""
        return _position(self._bound[True](key))

    def equal_range(
        self, key: Self.K
    ) -> _Equal[
        Self.K,
        Self.V,
        Self.o,
        Self.less,
        origin_of(self),
        origin_of(self)._get_owned_interior["links"],
    ]:
        """Borrow equivalent slots in insertion order, empty on a miss.

        No retained key. End the borrow before editing or moving the tree.
        O(log(n+2)) comparisons to find the bounds and O(log(n+2) + k)
        time including k results for O(1) comparisons. O(1) scratch.
        """
        return {
            Pointer(to=self),
            self._bound[False](key),
            self._bound[True](key),
        }

    def unlink(mut self, i: Int) raises HookError -> Optional[Int]:
        """Detach a linked slot and return its successor, or None at the end.

        A detached slot raises wrong_owner even in an empty tree. Keep
        all records bound and invalidate ranges. No key comparisons.
        O(log(n+2)) worst-case time and constant scratch.
        """
        if not self.linked(i):
            raise HookError.wrong_owner
        var link = self._nodes[i]._hook
        var successor = self._step[True](i)
        var repair = link.parent
        if link.left == _END:
            self._replace(i, link.right)
        elif link.right == _END:
            self._replace(i, link.left)
        else:
            # Transplant the actual successor. Moving its key would change
            # which record a caller's slot identifies.
            var parent = self._nodes[successor]._hook.parent
            if parent == i:
                repair = successor
            else:
                repair = parent
                var child = self._nodes[successor]._hook.right
                self._replace(successor, child)
                self._attach[True](successor, link.right)
            self._replace(i, successor)
            self._attach[False](successor, link.left)
            # Its new position had this height before the edit. If the
            # old right subtree keeps its height repair stops below us.
            self._nodes[successor]._hook.height = link.height
        self._nodes[i]._hook = _Hook(_END, _END, _END, 0)
        self._size -= 1
        self._repair(repair)
        return _position(successor)

    def clear(mut self):
        """Detach all slots, preserving bindings and invalidating ranges.

        Empty is a no-op. Visit only linked slots in O(1 + n) time and
        O(1) space without comparing keys or touching payloads.
        """
        var i = self._root
        while i != _END:
            var link = self._nodes[i]._hook
            if link.left != _END:
                self._nodes[i]._hook.left = _END
                i = link.left
            elif link.right != _END:
                self._nodes[i]._hook.right = _END
                i = link.right
            else:
                self._nodes[i]._hook = _Hook(_END, _END, _END, 0)
                i = link.parent
        self._size = 0
        self._root = _END


@fieldwise_init
struct _Equal[
    K: Comparable & Movable & Deinitable,
    V: Movable & Deinitable,
    o: MutOrigin,
    less: def(K, K) thin -> Bool,
    t: ImmOrigin,
    # The tree pointer keeps the view alive. This separate interior
    # origin invalidates all cursor copies on a mutating tree call.
    links: ImmOrigin,
](Copyable, Iterator, Movable):
    comptime Element = Int
    var _tree: ImmPointer[
        IntrusiveAVL[Self.K, Self.V, Self.o, Self.less], Self.t
    ]
    var _current: Int
    var _end: Int

    def __iter__(self) -> Self:
        return self.copy()

    def __next__(mut self) raises StopIteration -> Int:
        if self._current == self._end:
            raise StopIteration()
        var i = self._current
        self._current = self._tree[]._step[True](i)
        return i
