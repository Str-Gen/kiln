"""Top-down skew heap. Contracts and bounds: docs/heaps.md."""

from ._linked_heap import (
    _clone_all,
    _free_all,
    _free_node,
    _Link,
    _new_node,
    _NodePointer,
)
from .priority_heap import PriorityHeap, _heap_less


struct SkewHeap[
    T: Copyable & Deinitable & Comparable,
    less: def(T, T) thin -> Bool = _heap_less[T],
](Movable, PriorityHeap):
    """Self-adjusting binary tree whose every update is a meld.

    push, pop and merge are O(log(n+1)) amortized and O(n) worst, counting
    both heaps for merge. O(n+1) storage. Ties are unstable.
    """

    comptime Element = Self.T

    # child is the left subtree and next the right subtree.
    var _root: _Link[Self.T]
    var _size: Int

    def __init__(out self):
        """Create an empty heap in O(1)."""
        self._root = None
        self._size = 0

    def __init__(out self, *, copy: Self):
        """Copy every value into an independent heap of equal shape in O(n)."""
        self._root = _clone_all(copy._root)
        self._size = copy._size

    def __deinit__(deinit self):
        _free_all(self._root)

    def __len__(self) -> Int:
        """Return the live count in O(1)."""
        return self._size

    def peek(self) raises -> Self.T:
        """Return an independent copy of the minimum in O(1). Empty raises."""
        return self.peek_ref().copy()

    def peek_ref(self) raises -> ref[ImmOrigin(origin_of(self))] Self.T:
        """Borrow the minimum read-only in O(1). Empty raises.

        Finish using the reference before mutating, moving or destroying the heap.
        """
        if not self._root:
            raise Error("empty heap")
        return (
            self._root.value()
            .as_imm()
            .unsafe_origin_cast[ImmOrigin(origin_of(self))]()[]
            .value
        )

    @staticmethod
    def _meld(var a: _Link[Self.T], var b: _Link[Self.T]) -> _Link[Self.T]:
        # Merge the right spines from the top. Each visited node moves its
        # left subtree to the right and takes the rest of the meld on the left.
        if not a:
            return b
        if not b:
            return a
        if Self.less(b.value()[].value, a.value()[].value):
            swap(a, b)
        var root = a
        while True:
            var node = a.value()
            a = node[].next
            node[].next = node[].child
            if not a:
                node[].child = b
                return root
            if Self.less(b.value()[].value, a.value()[].value):
                swap(a, b)
            node[].child = a

    def push(mut self, var value: Self.T):
        """Take a value. O(log(n+1)) amortized, O(n) worst."""
        self._root = Self._meld(self._root, _new_node(value^))
        self._size += 1

    def insert(mut self, var value: Self.T):
        """Take a value, as push does. O(log(n+1)) amortized."""
        self.push(value^)

    def pop(mut self) raises -> Self.T:
        """Transfer the minimum; empty raises. O(log(n+1)) amortized, O(n) worst.
        """
        if not self._root:
            raise Error("empty heap")
        var root = self._root.value()
        self._root = Self._meld(root[].child, root[].next)
        self._size -= 1
        return _free_node(root)

    def merge(mut self, mut other: Self):
        """Move all donor values here and empty the distinct donor.

        O(log(n+m+1)) amortized, O(n+m) worst.
        """
        self._root = Self._meld(self._root, other._root)
        self._size += other._size
        other._root = None
        other._size = 0

    def clear(mut self):
        """Destroy all values and nodes in O(n+1)."""
        _free_all(self._root)
        self._root = None
        self._size = 0

    def validate(self) raises:
        """Check order and count in O(n+1) time and space. Corruption raises."""
        var count = 0
        var pending = List[_NodePointer[Self.T]]()
        if self._root:
            pending.append(self._root.value())
        while pending:
            var node = pending.pop()
            count += 1
            if count > self._size:
                raise Error("wrong heap size")
            for link in [node[].child, node[].next]:
                if link:
                    if Self.less(link.value()[].value, node[].value):
                        raise Error("heap order violated")
                    pending.append(link.value())
        if count != self._size:
            raise Error("wrong heap size")
