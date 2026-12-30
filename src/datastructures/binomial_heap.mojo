"""Binomial heap with handles. Contracts and bounds: docs/heaps.md."""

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


struct BinomialHeap[
    T: Copyable & Deinitable & Comparable,
    less: def(T, T) thin -> Bool = _heap_less[T],
](Movable, PriorityHeap):
    """Heap-ordered binomial trees, at most one of each degree.

    minimum is O(1). insert is O(1) amortized and O(log(n+1)) worst.
    extract_min, union, decrease_key and delete are O(log(n+1)) worst,
    counting both heaps for union. O(n+1) storage. Ties are unstable.
    Copies own fresh values. Existing handles keep naming the original.
    """

    comptime Element = Self.T
    comptime Handle = HeapHandle[Self.T]
    comptime _Node = _NodePointer[Self.T]

    # Roots run along next by ascending degree, children by descending.
    var _roots: _Link[Self.T]
    var _best: _Link[Self.T]
    var _size: Int
    var _handles: _HandleOwner

    def __init__(out self):
        """Create an empty heap in O(1)."""
        self._roots = None
        self._best = None
        self._size = 0
        self._handles = _HandleOwner()

    def __init__(out self, *, copy: Self):
        """Copy every value into an independent heap of equal shape in O(n)."""
        self._roots = _clone_all(copy._roots)
        self._best = None
        self._size = copy._size
        self._handles = _HandleOwner()
        self._refresh_best()

    def __deinit__(deinit self):
        _free_all(self._roots)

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

    @staticmethod
    def _link(var a: Self._Node, var b: Self._Node) -> Self._Node:
        # Detached roots of equal degree. The loser joins the winner.
        if Self.less(b[].value, a[].value):
            swap(a, b)
        b[].parent = a
        b[].next = a[].child
        a[].child = b
        a[].degree += 1
        return a

    def _refresh_best(mut self):
        self._best = self._roots
        var root = self._roots
        while root:
            if Self.less(root.value()[].value, self._best.value()[].value):
                self._best = root
            root = root.value()[].next

    def _add(mut self, node: Self._Node):
        # Binary increment. Every link removes a root that an earlier
        # insertion paid for, so n insertions perform fewer than n links.
        if not self._best or Self.less(
            node[].value, self._best.value()[].value
        ):
            self._best = node
        var tree = node
        while self._roots and (self._roots.value()[].degree == tree[].degree):
            var root = self._roots.value()
            self._roots = root[].next
            var winner = Self._link(root, tree)
            # An equally good tree can beat the cached minimum.
            if self._best.value()[].parent:
                self._best = winner
            tree = winner
        tree[].next = self._roots
        self._roots = tree
        self._size += 1

    def push(mut self, var value: Self.T):
        """Take a value. O(1) amortized, O(log(n+1)) worst."""
        self._add(_new_node(value^))

    def insert(mut self, var value: Self.T) -> Self.Handle:
        """Take a value and return a handle to it. O(1) amortized."""
        var node = _new_node(value^)
        self._add(node)
        return self._handles.issue(node)

    def _unite(mut self, var other: _Link[Self.T]):
        # Binary addition of two root lists by ascending degree, in
        # O(log(n+m+1)). The caller refreshes the cached minimum.
        var ours = self._roots
        var carry: _Link[Self.T] = None
        var tail: _Link[Self.T] = None
        self._roots = None
        while ours or other or carry:
            var degree = Int.max
            for link in [ours, other, carry]:
                if link:
                    degree = min(degree, link.value()[].degree)
            # At most one tree of this degree comes from each source.
            var digit: _Link[Self.T] = None
            var next_carry: _Link[Self.T] = None
            if carry and carry.value()[].degree == degree:
                digit = carry
                carry = None
            if ours and ours.value()[].degree == degree:
                var tree = ours.value()
                ours = tree[].next
                if digit:
                    next_carry = Self._link(digit.value(), tree)
                    digit = None
                else:
                    digit = tree
            if other and other.value()[].degree == degree:
                var tree = other.value()
                other = tree[].next
                if digit:
                    next_carry = Self._link(digit.value(), tree)
                    digit = None
                else:
                    digit = tree
            if next_carry:
                carry = next_carry
            if digit:
                digit.value()[].next = None
                if tail:
                    tail.value()[].next = digit
                else:
                    self._roots = digit
                tail = digit

    def _remove_root(mut self, target: Self._Node) -> Self.T:
        var previous: _Link[Self.T] = None
        var root = self._roots.value()
        while root != target:
            previous = root
            root = root[].next.value()
        if previous:
            previous.value()[].next = target[].next
        else:
            self._roots = target[].next
        # Children descend in degree. Reversing them gives a root list.
        var children: _Link[Self.T] = None
        var child = target[].child
        while child:
            var node = child.value()
            child = node[].next
            node[].parent = None
            node[].next = children
            children = node
        self._unite(children)
        self._refresh_best()
        self._size -= 1
        return _free_node(target)

    def pop(mut self) raises -> Self.T:
        """Transfer the minimum in O(log(n+1)). Empty raises."""
        if not self._best:
            raise Error("empty heap")
        return self._remove_root(self._best.value())

    def merge(mut self, mut other: Self):
        """Move all donor values here and empty the distinct donor.

        O(log(n+m+1)) worst. Handles follow their values.
        """
        if not other._roots:
            return
        self._unite(other._roots)
        self._refresh_best()
        self._size += other._size
        self._handles.absorb(other._handles)
        other._roots = None
        other._best = None
        other._size = 0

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

    @staticmethod
    def _swap_payloads(a: Self._Node, b: Self._Node):
        # The tree shape stays put, so redirect both tickets.
        a.swap_pointees(b)
        swap(a[].parent, b[].parent)
        swap(a[].child, b[].child)
        swap(a[].next, b[].next)
        swap(a[].degree, b[].degree)
        for node in [a, b]:
            if node[].ticket:
                node[].ticket.value()[].node = node

    def decrease_key(mut self, handle: Self.Handle, var value: Self.T) raises:
        """Replace a value by one that is not ordered after it.

        O(log(n+1)) worst plus O(alpha) amortized to check the handle.
        Reject a bad handle or a later value before changing the heap.
        """
        var node = self._handles.resolve(handle)
        if Self.less(node[].value, value):
            raise Error("decrease_key would increase the value")
        node[].value = value^
        while node[].parent:
            var parent = node[].parent.value()
            if not Self.less(node[].value, parent[].value):
                break
            Self._swap_payloads(node, parent)
            node = parent
        if Self.less(node[].value, self._best.value()[].value):
            self._best = node

    def delete(mut self, handle: Self.Handle) raises -> Self.T:
        """Remove and return the named value in O(log(n+1)) worst.

        Checking the handle adds O(alpha) amortized. Reject a bad handle.
        """
        var node = self._handles.resolve(handle)
        while node[].parent:
            var parent = node[].parent.value()
            Self._swap_payloads(node, parent)
            node = parent
        return self._remove_root(node)

    def clear(mut self):
        """Destroy all values and nodes in O(n+1), expiring all handles."""
        _free_all(self._roots)
        self._roots = None
        self._best = None
        self._size = 0

    def validate(self) raises:
        """Check order, degrees, the minimum and count in O(n+1) time and space.
        """
        if Bool(self._best) != Bool(self._roots):
            raise Error("invalid cached minimum")
        var pending = List[Self._Node]()
        var count = 0
        var degree = -1
        var saw_best = False
        var root = self._roots
        while root:
            var node = root.value()
            if node[].parent or node[].degree <= degree:
                raise Error("noncanonical binomial roots")
            if Self.less(node[].value, self._best.value()[].value):
                raise Error("incorrect minimum")
            saw_best = saw_best or node == self._best.value()
            degree = node[].degree
            pending.append(node)
            root = node[].next
        if self._best and not saw_best:
            raise Error("minimum is not a root")
        while pending:
            var node = pending.pop()
            count += 1
            if node[].ticket and (
                not node[].ticket.value()[].node
                or node[].ticket.value()[].node.value() != node
            ):
                raise Error("misdirected heap handle")
            var expected = node[].degree
            var child = node[].child
            while child:
                var c = child.value()
                expected -= 1
                if (
                    c[].degree != expected
                    or not c[].parent
                    or c[].parent.value() != node
                ):
                    raise Error("invalid binomial child")
                if Self.less(c[].value, node[].value):
                    raise Error("heap order violated")
                pending.append(c)
                child = c[].next
            if expected != 0:
                raise Error("wrong degree")
        if count != self._size:
            raise Error("wrong heap size")
