"""Fibonacci heap with handles. Contracts and bounds: docs/heaps.md."""

from std.sys import size_of
from ._linked_heap import (
    _clone_all,
    _free_all,
    _free_node,
    _HandleOwner,
    HeapHandle,
    _Link,
    _new_node,
    _NodePointer,
)
from .priority_heap import PriorityHeap, _heap_less


struct FibonacciHeap[
    T: Copyable & Deinitable & Comparable,
    less: def(T, T) thin -> Bool = _heap_less[T],
](Movable, PriorityHeap):
    """Lazily consolidated heap-ordered trees with cascading cuts.

    minimum and union are O(1) worst. insert is O(1) worst. decrease_key is
    O(1) amortized. extract_min and delete are O(log(n+1)) amortized. The
    last three are O(n) worst. O(n+1) storage. Ties are unstable.
    Copies own fresh values. Existing handles keep naming the original.
    """

    comptime Element = Self.T
    comptime Handle = HeapHandle[Self.T]
    comptime _Node = _NodePointer[Self.T]
    # A node of degree d heads at least F(d+2) >= 2^(d/2) nodes, so twice
    # the address width bounds every degree.
    comptime _RANKS = 16 * size_of[Int]()

    var _head: _Link[Self.T]
    var _tail: _Link[Self.T]
    var _best: _Link[Self.T]
    var _size: Int
    var _handles: _HandleOwner

    def __init__(out self):
        """Create an empty heap in O(1)."""
        self._head = None
        self._tail = None
        self._best = None
        self._size = 0
        self._handles = _HandleOwner()

    def __init__(out self, *, copy: Self):
        """Copy every value into an independent heap of equal shape in O(n)."""
        self._head = _clone_all(copy._head)
        self._tail = self._head
        self._best = self._head
        self._size = copy._size
        self._handles = _HandleOwner()
        var root = self._head
        while root:
            if Self.less(root.value()[].value, self._best.value()[].value):
                self._best = root
            self._tail = root
            root = root.value()[].next

    def __deinit__(deinit self):
        _free_all(self._head)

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
        if not self._best:
            raise Error("empty heap")
        return (
            self._best.value()
            .as_imm()
            .unsafe_origin_cast[ImmOrigin(origin_of(self))]()[]
            .value
        )

    def _append_root(mut self, node: Self._Node):
        node[].parent = None
        node[].marked = False
        node[].prev = self._tail
        node[].next = None
        if self._tail:
            self._tail.value()[].next = node
        else:
            self._head = node
        self._tail = node
        if not self._best or Self.less(
            node[].value, self._best.value()[].value
        ):
            self._best = node

    def _unlink(mut self, node: Self._Node):
        # Detach from the sibling list, leaving the node's own links stale.
        if node[].prev:
            node[].prev.value()[].next = node[].next
        elif node[].parent:
            node[].parent.value()[].child = node[].next
        else:
            self._head = node[].next
        if node[].next:
            node[].next.value()[].prev = node[].prev
        elif not node[].parent:
            self._tail = node[].prev
        if node[].parent:
            node[].parent.value()[].degree -= 1

    def push(mut self, var value: Self.T):
        """Take a value in O(1)."""
        self._append_root(_new_node(value^))
        self._size += 1

    def insert(mut self, var value: Self.T) -> Self.Handle:
        """Take a value and return a handle to it in O(1)."""
        var node = _new_node(value^)
        self._append_root(node)
        self._size += 1
        return self._handles.issue(node)

    def merge(mut self, mut other: Self):
        """Move all donor values here in O(1) and empty the distinct donor.

        Handles follow their values.
        """
        if not other._head:
            return
        if self._tail:
            self._tail.value()[].next = other._head
            other._head.value()[].prev = self._tail
            if Self.less(
                other._best.value()[].value, self._best.value()[].value
            ):
                self._best = other._best
        else:
            self._head = other._head
            self._best = other._best
        self._tail = other._tail
        self._size += other._size
        self._handles.absorb(other._handles)
        other._head = None
        other._tail = None
        other._best = None
        other._size = 0

    @staticmethod
    def _link(var a: Self._Node, var b: Self._Node) -> Self._Node:
        # Detached roots of equal degree. The loser joins the winner.
        if Self.less(b[].value, a[].value):
            swap(a, b)
        b[].parent = a
        b[].marked = False
        b[].prev = None
        b[].next = a[].child
        if a[].child:
            a[].child.value()[].prev = b
        a[].child = b
        a[].degree += 1
        return a

    def _consolidate(mut self):
        var ranks = Array[_Link[Self.T], Self._RANKS](fill=None)
        var high = -1
        var root = self._head
        self._head = None
        self._tail = None
        self._best = None
        while root:
            var tree = root.value()
            root = tree[].next
            while ranks[tree[].degree]:
                var degree = tree[].degree
                var other = ranks[degree].value()
                ranks[degree] = None
                tree = Self._link(other, tree)
            ranks[tree[].degree] = tree
            high = max(high, tree[].degree)
        for degree in range(high + 1):
            if ranks[degree]:
                self._append_root(ranks[degree].value())

    def _cut(mut self, var node: Self._Node):
        # The first lost child marks a non-root. The second moves it to the
        # root list and charges the loss to its own parent.
        while node[].parent:
            var parent = node[].parent.value()
            self._unlink(node)
            self._append_root(node)
            if not parent[].parent:
                return
            if not parent[].marked:
                parent[].marked = True
                return
            node = parent

    def _remove(mut self, node: Self._Node) -> Self.T:
        self._cut(node)
        self._unlink(node)
        # Splice the children into the root chain. Consolidation follows
        # only next links and rebuilds every other root field.
        var child = node[].child
        while child:
            var following = child.value()[].next
            child.value()[].next = self._head
            self._head = child
            child = following
        self._consolidate()
        self._size -= 1
        return _free_node(node)

    def pop(mut self) raises -> Self.T:
        """Transfer the minimum; empty raises. O(log(n+1)) amortized, O(n) worst.
        """
        if not self._best:
            raise Error("empty heap")
        return self._remove(self._best.value())

    def contains(self, handle: HeapHandle[Self.T]) -> Bool:
        """Test whether the handle names a value here. O(alpha) amortized."""
        return Bool(self._handles.find(handle))

    def __getitem__(
        self, handle: HeapHandle[Self.T]
    ) raises -> ref[ImmOrigin(origin_of(self))] Self.T:
        """Borrow the named value read-only. O(alpha) amortized.

        Reject expired and foreign handles.
        """
        return (
            self._handles.resolve(handle)
            .as_imm()
            .unsafe_origin_cast[ImmOrigin(origin_of(self))]()[]
            .value
        )

    def decrease_key(mut self, handle: Self.Handle, var value: Self.T) raises:
        """Replace a value by one that is not ordered after it.

        O(1) amortized plus O(alpha) amortized to check the handle, O(n) worst.
        Reject a bad handle or a later value before changing the heap.
        """
        var node = self._handles.resolve(handle)
        if Self.less(node[].value, value):
            raise Error("decrease_key would increase the value")
        node[].value = value^
        if node[].parent and Self.less(
            node[].value, node[].parent.value()[].value
        ):
            self._cut(node)
        elif Self.less(node[].value, self._best.value()[].value):
            self._best = node

    def delete(mut self, handle: Self.Handle) raises -> Self.T:
        """Remove and return the named value. Reject a bad handle.

        O(log(n+1)) amortized, O(n) worst.
        """
        return self._remove(self._handles.resolve(handle))

    def clear(mut self):
        """Destroy all values and nodes in O(n+1), expiring all handles."""
        _free_all(self._head)
        self._head = None
        self._tail = None
        self._best = None
        self._size = 0

    def validate(self) raises:
        """Check links, degrees, marks, the minimum and count in O(n+1) time and space.
        """
        if Bool(self._best) != Bool(self._head):
            raise Error("invalid cached minimum")
        var count = 0
        var saw_best = False
        var parents: List[_Link[Self.T]] = [None]
        while parents:
            var parent = parents.pop()
            var link = parent.value()[].child if parent else self._head
            var previous: _Link[Self.T] = None
            var children = 0
            while link:
                var node = link.value()
                count += 1
                children += 1
                if count > self._size:
                    raise Error("wrong heap size")
                if node[].parent != parent or node[].prev != previous:
                    raise Error("invalid Fibonacci siblings")
                if parent:
                    # Later siblings were linked earlier and at most one
                    # child has been lost since.
                    var older = parent.value()[].degree - children
                    if node[].degree < older - 1:
                        raise Error("invalid Fibonacci degree")
                    if Self.less(node[].value, parent.value()[].value):
                        raise Error("heap order violated")
                else:
                    if node[].marked:
                        raise Error("marked Fibonacci root")
                    if Self.less(node[].value, self._best.value()[].value):
                        raise Error("incorrect minimum")
                    saw_best = saw_best or node == self._best.value()
                if node[].ticket and (
                    not node[].ticket.value()[].node
                    or node[].ticket.value()[].node.value() != node
                ):
                    raise Error("misdirected heap handle")
                parents.append(node)
                previous = node
                link = node[].next
            if parent:
                if children != parent.value()[].degree:
                    raise Error("wrong degree")
            elif self._tail != previous:
                raise Error("wrong root tail")
        if count != self._size:
            raise Error("wrong heap size")
        if self._best and not saw_best:
            raise Error("minimum is not a root")
