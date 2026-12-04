"""Scalar owning heap variants. Contracts and bounds: docs/heaps.md."""
from std.collections import ImmSpan, Span


def _heap_less[T: Comparable](a: T, b: T) -> Bool:
    return a < b


trait PriorityHeap(Copyable, Deinitable, Sized):
    """Owning priority queue protocol; operation bounds depend on the variant.

    push takes ownership; peek copies; pop transfers. Empty peek/pop raise.
    merge empties a distinct donor. Ordering is a stable strict weak order.
    """

    comptime Element: Copyable & Deinitable & Comparable

    def __init__(out self):
        ...

    def push(mut self, var value: Self.Element):
        ...

    def peek(self) raises -> Self.Element:
        ...

    def pop(mut self) raises -> Self.Element:
        ...

    def merge(mut self, mut other: Self):
        ...

    def clear(mut self):
        ...

    def validate(self) raises:
        ...


struct DAryHeap[
    T: Copyable & Deinitable & Comparable,
    arity: Int = 2,
    less: def(T, T) thin -> Bool = _heap_less[T],
](Movable, PriorityHeap):
    """Contiguous d-ary heap; less(a,b) means a has higher priority.

    Arity must be >= 2. Ordering must be stable and strictly weak. Values are
    owned, ties are unstable, and the top can be borrowed read-only.
    See docs/heaps.md.
    """

    comptime Element = Self.T

    var _data: List[Self.T]

    def __init__(out self):
        """O(1) empty construction; arity is checked at compile time."""
        comptime assert Self.arity >= 2, "heap arity must be at least two"
        self._data = List[Self.T]()

    def __init__(out self, values: List[Self.T]):
        """Borrow a list and build a heap in O(n), including empty input."""
        self = Self(Span(values))

    def __init__(out self, values: ImmSpan[Self.T, _]):
        """Copy and bottom-up heapify a borrowed span in O(n); empty is valid.
        """
        self = Self()
        self._data.reserve(len(values))
        self._data.extend(values)
        if len(self) > 1:
            for i in range((len(self) - 2) // Self.arity, -1, -1):
                self._down(i)

    def __len__(self) -> Int:
        """O(1) live count, including zero."""
        return len(self._data)

    def _down(mut self, var pos: Int):
        # Guard before multiplication; child indices cannot overflow.
        while len(self) > 1 and pos <= (len(self) - 2) // Self.arity:
            var first = pos * Self.arity + 1
            var best = first
            var end = first + min(Self.arity, len(self) - first)
            for child in range(first + 1, end):
                if Self.less(self._data[child], self._data[best]):
                    best = child
            if not Self.less(self._data[best], self._data[pos]):
                break
            self._data.swap_elements(best, pos)
            pos = best

    def push(mut self, var value: Self.T):
        """Take a value; O(log_d(n+1)) comparisons plus amortized O(1) growth.
        """
        self._data.append(value^)
        var pos = len(self) - 1
        while pos > 0:
            var parent = (pos - 1) // Self.arity
            if not Self.less(self._data[pos], self._data[parent]):
                break
            self._data.swap_elements(pos, parent)
            pos = parent

    def peek(self) raises -> Self.T:
        """Return an independent top copy in O(1) plus copy cost; empty raises.
        """
        return self.peek_ref().copy()

    def peek_ref(self) raises -> ref[self._data[0]] Self.T:
        """Borrow the top read-only in O(1); empty raises.

        Finish using the reference before mutating, moving or destroying the heap.
        """
        if len(self) == 0:
            raise Error("empty heap")
        return self._data[0]

    def pop(mut self) raises -> Self.T:
        """Transfer top; empty raises unchanged. O(d log_d(n+1)) heap work."""
        if len(self) == 0:
            raise Error("empty heap")
        self._data.swap_elements(0, len(self) - 1)
        var result = self._data.pop()
        self._down(0)
        return result^

    def merge(mut self, mut other: Self):
        """Transfer all donor values and empty donor; O(n+m) heapify and moves.

        Borrow checking requires distinct heaps. Empty donors are a no-op.
        """
        if len(other) == 0:
            return
        while len(other._data) > 0:
            self._data.append(other._data.pop())
        other.clear()
        for i in range((len(self) - 2) // Self.arity, -1, -1):
            self._down(i)

    def clear(mut self):
        """Destroy values and release capacity in O(n+1); valid when empty."""
        self._data = List[Self.T]()

    def validate(self) raises:
        """Read-only O(n) heap-order diagnostic; corruption raises Error."""
        for i in range(1, len(self)):
            if Self.less(self._data[i], self._data[(i - 1) // Self.arity]):
                raise Error("heap order violated")


struct _HeapNode[T: Copyable & Deinitable](Copyable, Movable):
    var value: Optional[Self.T]
    var child: Int
    var next: Int
    var degree: Int

    def __init__(out self, var value: Self.T):
        self.value = value^
        self.child = -1
        self.next = -1
        self.degree = 0


struct _MeldHeap[
    T: Copyable & Deinitable & Comparable,
    kind: Int,
    less: def(T, T) thin -> Bool = _heap_less[T],
](Movable, PriorityHeap):
    """Shared arena for binomial (0), Fibonacci (1), pairing (2), skew (3).

    Algorithms specialize at compile time. Fibonacci supports the non-addressable
    subset (lazy roots and consolidation; no decrease-key/cascading cuts).
    Nodes own Optional values; vacant slots are reused. No pointers escape.
    See docs/heaps.md for per-variant bounds and the linear arena-transfer cost.
    """

    comptime Element = Self.T

    var _nodes: List[_HeapNode[Self.T]]
    var _free: List[Int]
    var _root: Int
    var _tail: Int
    var _best: Int
    var _size: Int

    def __init__(out self):
        """Construct an empty heap in O(1)."""
        comptime assert 0 <= Self.kind and Self.kind <= 3
        self._nodes = List[_HeapNode[Self.T]]()
        self._free = List[Int]()
        self._root = -1
        self._tail = -1
        self._best = -1
        self._size = 0

    def __len__(self) -> Int:
        """Return live count in O(1)."""
        return self._size

    def _before(self, a: Int, b: Int) -> Bool:
        return Self.less(
            self._nodes[a].value.value(), self._nodes[b].value.value()
        )

    def _allocate(mut self, var value: Self.T) -> Int:
        var index = len(self._nodes)
        if len(self._free) > 0:
            index = self._free.pop()
            self._nodes[index] = _HeapNode[Self.T](value^)
        else:
            self._nodes.append(_HeapNode[Self.T](value^))
        self._size += 1
        return index

    def _link(mut self, var a: Int, var b: Int) -> Int:
        # Detached roots: loser becomes the winner's first child.
        if a == -1:
            return b
        if b == -1:
            return a
        if self._before(b, a):
            swap(a, b)
        self._nodes[b].next = self._nodes[a].child
        self._nodes[a].child = b
        self._nodes[a].degree += 1
        return a

    def _skew_meld(mut self, var a: Int, var b: Int) -> Int:
        # Explicit path prevents call-stack overflow on adversarial trees.
        var path = List[Int]()
        while a != -1 and b != -1:
            if self._before(b, a):
                swap(a, b)
            path.append(a)
            a = self._nodes[a].next
        var result = b if a == -1 else a
        while len(path) > 0:
            var node = path.pop()
            self._nodes[node].next = self._nodes[node].child
            self._nodes[node].child = result
            result = node
        return result

    def _append_root(mut self, node: Int):
        self._nodes[node].next = -1
        if self._root == -1:
            self._root = node
        else:
            self._nodes[self._tail].next = node
        self._tail = node
        if self._best == -1 or self._before(node, self._best):
            self._best = node

    def _consolidate(mut self):
        var ranks = List[Int]()
        var current = self._root
        self._root = -1
        self._tail = -1
        self._best = -1
        while current != -1:
            var following = self._nodes[current].next
            self._nodes[current].next = -1
            var rank = self._nodes[current].degree
            while True:
                while len(ranks) <= rank:
                    ranks.append(-1)
                if ranks[rank] == -1:
                    ranks[rank] = current
                    break
                current = self._link(current, ranks[rank])
                ranks[rank] = -1
                rank += 1
            current = following
        for i in range(len(ranks)):
            if ranks[i] != -1:
                self._append_root(ranks[i])

    def _add_tree(mut self, node: Int):
        comptime if Self.kind <= 1:
            self._append_root(node)
            comptime if Self.kind == 0:
                self._consolidate()
        elif Self.kind == 2:
            self._root = self._link(self._root, node)
            self._best = self._root
        else:
            self._root = self._skew_meld(self._root, node)
            self._best = self._root

    def push(mut self, var value: Self.T):
        """Take a value; empty valid. Heap work: binomial O(log n), Fibonacci
        and pairing O(1), skew O(n) worst/O(log n) amortized. Arena growth adds
        O(H) worst/O(1) amortized; H is retained slot count.
        """
        var node = self._allocate(value^)
        self._add_tree(node)

    def peek(self) raises -> Self.T:
        """Independent top copy in O(1) plus copy cost; empty raises unchanged.
        """
        return self.peek_ref().copy()

    def peek_ref(self) raises -> ref[self._nodes[0].value.value()] Self.T:
        """Borrow the top read-only in O(1); empty raises.

        Finish using the reference before mutating, moving or destroying the heap.
        """
        if self._best == -1:
            raise Error("empty heap")
        return self._nodes[self._best].value.value()

    def _pair_children(mut self, var child: Int) -> Int:
        # Standard two-pass pairing: left-to-right pairs, right-to-left fold.
        var pairs = List[Int]()
        while child != -1:
            var a = child
            var b = self._nodes[a].next
            self._nodes[a].next = -1
            if b == -1:
                child = -1
                pairs.append(a)
            else:
                child = self._nodes[b].next
                self._nodes[b].next = -1
                pairs.append(self._link(a, b))
        var result = -1
        while len(pairs) > 0:
            result = self._link(pairs.pop(), result)
        return result

    def pop(mut self) raises -> Self.T:
        """Transfer top; empty raises unchanged. Binomial O(log n) heap work;
        others O(n) worst; Fibonacci/skew O(log n) amortized. Free-list
        growth is separate; no stronger pairing amortized bound claimed.
        Retain vacant arena slots until clear; no recursive destruction.
        """
        if self._best == -1:
            raise Error("empty heap")
        var removed = self._best
        comptime if Self.kind <= 1:
            var previous = -1
            var current = self._root
            while current != removed:
                previous = current
                current = self._nodes[current].next
            var following = self._nodes[removed].next
            if previous == -1:
                self._root = following
            else:
                self._nodes[previous].next = following
            if self._tail == removed:
                self._tail = previous
            self._best = -1
            var child = self._nodes[removed].child
            while child != -1:
                var next_child = self._nodes[child].next
                self._append_root(child)
                child = next_child
            self._consolidate()
        elif Self.kind == 2:
            self._root = self._pair_children(self._nodes[removed].child)
            self._best = self._root
        else:
            var left = self._nodes[removed].child
            var right = self._nodes[removed].next
            self._root = self._skew_meld(left, right)
            self._best = self._root
        var result = self._nodes[removed].value.take()
        self._nodes[removed].child = -1
        self._nodes[removed].next = -1
        self._nodes[removed].degree = 0
        self._free.append(removed)
        self._size -= 1
        return result^

    def merge(mut self, mut other: Self):
        """Transfer donor's live nodes, empty/release donor; distinct borrows.

        Arena remapping costs O(H_other) plus receiver growth O(H_self) worst.
        Then binomial O(log(n+m)), Fibonacci/pairing O(1), skew O(n+m) worst.
        Empty donor is cleared. Values move without copying. See full bounds.
        """
        if len(other) == 0:
            other.clear()
            return
        var mapping = List[Int](length=len(other._nodes), fill=-1)
        for i in range(len(other._nodes)):
            if other._nodes[i].value:
                mapping[i] = self._allocate(other._nodes[i].value.take())
        for i in range(len(other._nodes)):
            if mapping[i] != -1:
                var target = mapping[i]
                var child = other._nodes[i].child
                var following = other._nodes[i].next
                self._nodes[target].child = (
                    -1 if child == -1 else mapping[child]
                )
                self._nodes[target].next = (
                    -1 if following == -1 else mapping[following]
                )
                self._nodes[target].degree = other._nodes[i].degree
        var root = mapping[other._root]
        comptime if Self.kind <= 1:
            if self._root == -1:
                self._root = root
            else:
                self._nodes[self._tail].next = root
            self._tail = mapping[other._tail]
            var best = mapping[other._best]
            if self._best == -1 or self._before(best, self._best):
                self._best = best
            comptime if Self.kind == 0:
                self._consolidate()
        else:
            self._add_tree(root)
        other.clear()

    def clear(mut self):
        """Destroy values/release arena in O(H+1), even if logically empty."""
        self = Self()

    def _check_node(self, node: Int) raises:
        if node < 0 or node >= len(self._nodes):
            raise Error("invalid heap link")
        if not self._nodes[node].value:
            raise Error("link to vacant node")

    def validate(self) raises:
        """Read-only O(H+1) time/space structural diagnostic; corruption raises.

        Check reachability, order, counts, free slots, and binomial ranks.
        """
        var seen = List[Bool](length=len(self._nodes), fill=False)
        var pending = List[Int]()
        var root = self._root
        var previous_rank = -1
        comptime if Self.kind <= 1:
            while root != -1:
                self._check_node(root)
                if seen[root]:
                    raise Error("root cycle")
                seen[root] = True
                pending.append(root)
                comptime if Self.kind == 0:
                    if self._nodes[root].degree <= previous_rank:
                        raise Error("noncanonical binomial roots")
                    previous_rank = self._nodes[root].degree
                if self._nodes[root].next == -1 and self._tail != root:
                    raise Error("wrong root tail")
                root = self._nodes[root].next
        else:
            if root != -1:
                self._check_node(root)
                seen[root] = True
                pending.append(root)
        if self._size == 0:
            if self._root != -1 or self._best != -1 or self._tail != -1:
                raise Error("invalid empty heap")
        else:
            self._check_node(self._best)
            if not seen[self._best]:
                raise Error("top is not a root")
        var count = 0
        while len(pending) > 0:
            var node = pending.pop()
            count += 1
            if self._before(node, self._best):
                raise Error("incorrect top")
            var children = List[Int]()
            comptime if Self.kind == 3:
                if self._nodes[node].child != -1:
                    children.append(self._nodes[node].child)
                if self._nodes[node].next != -1:
                    children.append(self._nodes[node].next)
            else:
                var child = self._nodes[node].child
                while child != -1:
                    self._check_node(child)
                    children.append(child)
                    if len(children) > len(self._nodes):
                        raise Error("child cycle")
                    child = self._nodes[child].next
                if len(children) != self._nodes[node].degree:
                    raise Error("wrong degree")
            for i in range(len(children)):
                var child = children[i]
                self._check_node(child)
                if seen[child]:
                    raise Error("duplicate reachable node")
                seen[child] = True
                if self._before(child, node):
                    raise Error("heap order violated")
                comptime if Self.kind <= 1:
                    if self._nodes[child].degree != len(children) - i - 1:
                        raise Error("invalid binomial child rank")
                pending.append(child)
        if count != len(self):
            raise Error("wrong heap size")
        for i in range(len(self._free)):
            var slot = self._free[i]
            if slot < 0 or slot >= len(self._nodes):
                raise Error("invalid free slot")
            if seen[slot] or self._nodes[slot].value:
                raise Error("duplicate or occupied free slot")
            seen[slot] = True
        for i in range(len(seen)):
            if not seen[i]:
                raise Error("unreachable arena slot")


comptime BinomialHeap[
    T: Copyable & Deinitable & Comparable,
    less: def(T, T) thin -> Bool = _heap_less[T],
] = _MeldHeap[T, 0, less]
comptime FibonacciHeap[
    T: Copyable & Deinitable & Comparable,
    less: def(T, T) thin -> Bool = _heap_less[T],
] = _MeldHeap[T, 1, less]
comptime PairingHeap[
    T: Copyable & Deinitable & Comparable,
    less: def(T, T) thin -> Bool = _heap_less[T],
] = _MeldHeap[T, 2, less]
comptime SkewHeap[
    T: Copyable & Deinitable & Comparable,
    less: def(T, T) thin -> Bool = _heap_less[T],
] = _MeldHeap[T, 3, less]
