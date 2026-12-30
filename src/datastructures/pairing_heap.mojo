"""Two-pass pairing heap. Contracts and bounds: docs/heaps.md."""

from ._linked_heap import (
    _clone_all,
    _free_all,
    _free_node,
    _Link,
    _new_node,
    _NodePointer,
)
from .priority_heap import PriorityHeap, _heap_less


struct PairingHeap[
    T: Copyable & Deinitable & Comparable,
    less: def(T, T) thin -> Bool = _heap_less[T],
](Movable, PriorityHeap):
    """Self-adjusting multiway tree with O(1) push and merge.

    pop is O(n) worst and O(log(n+1)) amortized (Fredman, Sedgewick, Sleator
    and Tarjan, 1986). O(n+1) storage. Ties are unstable. For handles and
    priority changes use AddressablePairingHeap.
    """

    comptime Element = Self.T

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
    def _link(
        var a: _NodePointer[Self.T], var b: _NodePointer[Self.T]
    ) -> _NodePointer[Self.T]:
        # Detached roots. The loser becomes the winner's first child.
        if Self.less(b[].value, a[].value):
            swap(a, b)
        b[].next = a[].child
        a[].child = b
        return a

    def _include(mut self, tree: _NodePointer[Self.T]):
        self._root = Self._link(
            self._root.value(), tree
        ) if self._root else tree

    def push(mut self, var value: Self.T):
        """Take a value in O(1)."""
        self._include(_new_node(value^))
        self._size += 1

    def insert(mut self, var value: Self.T):
        """Take a value, as push does, in O(1)."""
        self.push(value^)

    def pop(mut self) raises -> Self.T:
        """Transfer the minimum; empty raises. O(log(n+1)) amortized, O(n) worst.
        """
        if not self._root:
            raise Error("empty heap")
        var root = self._root.value()
        # Link siblings in pairs left to right, stacking the winners on
        # their next links. Then fold the stack, which is right to left.
        var rest = root[].child
        var stack: _Link[Self.T] = None
        while rest:
            var tree = rest.value()
            rest = tree[].next
            tree[].next = None
            if rest:
                var second = rest.value()
                rest = second[].next
                second[].next = None
                tree = Self._link(tree, second)
            tree[].next = stack
            stack = tree
        self._root = None
        while stack:
            var tree = stack.value()
            stack = tree[].next
            tree[].next = None
            self._include(tree)
        self._size -= 1
        return _free_node(root)

    def merge(mut self, mut other: Self):
        """Move all donor values here in O(1) and empty the distinct donor."""
        if not other._root:
            return
        self._include(other._root.take())
        self._size += other._size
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
            if self._root.value()[].next:
                raise Error("pairing root has a sibling")
            pending.append(self._root.value())
        while pending:
            var node = pending.pop()
            count += 1
            if count > self._size:
                raise Error("wrong heap size")
            var child = node[].child
            while child:
                if Self.less(child.value()[].value, node[].value):
                    raise Error("heap order violated")
                pending.append(child.value())
                if len(pending) > self._size:
                    raise Error("wrong heap size")
                child = child.value()[].next
        if count != self._size:
            raise Error("wrong heap size")
