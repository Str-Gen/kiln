"""Contiguous d-ary heap. Contracts and bounds: docs/heaps.md."""

from std.collections import ImmSpan, Span
from .priority_heap import PriorityHeap, _heap_less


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
        self._heapify()

    def __len__(self) -> Int:
        """O(1) live count, including zero."""
        return len(self._data)

    def _heapify(mut self):
        if len(self) > 1:
            for i in range((len(self) - 2) // Self.arity, -1, -1):
                self._down(i)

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

    def insert(mut self, var value: Self.T):
        """Take a value, as push does, in O(log_d(n+1)) comparisons."""
        self.push(value^)

    def merge(mut self, mut other: Self):
        """Transfer all donor values and empty the donor.

        For s values in the smaller heap and N in total, use
        O(min(N, s log_d(N+1))) comparisons and s moves between buffers,
        plus amortized growth. Borrow checking requires distinct heaps.
        """
        if len(other) > len(self):
            swap(self._data, other._data)
        var total = len(self) + len(other)
        var height = 1
        var reach = total
        while reach >= Self.arity:
            reach //= Self.arity
            height += 1
        # Sifting costs at most height comparisons per moved value.
        # Rebuilding visits every value, whatever the smaller size.
        if len(other) <= total // height:
            while len(other) > 0:
                self.push(other._data.pop())
        else:
            while len(other) > 0:
                self._data.append(other._data.pop())
            self._heapify()
        other.clear()

    def clear(mut self):
        """Destroy values and release capacity in O(n+1); valid when empty."""
        self._data = List[Self.T]()

    def validate(self) raises:
        """Read-only O(n) heap-order diagnostic; corruption raises Error."""
        for i in range(1, len(self)):
            if Self.less(self._data[i], self._data[(i - 1) // Self.arity]):
                raise Error("heap order violated")
