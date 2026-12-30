"""Comparator adapter over Mojo's binary max-heap; no duplicate heap engine."""
from std.collections.binary_heap import BinaryHeap


@fieldwise_init
struct _HeapValue[T: Copyable & Deinitable, before: def(T, T) thin -> Bool](
    Comparable, Copyable, Movable
):
    var value: Self.T

    def unwrap(deinit self) -> Self.T:
        return self.value^

    def __lt__(self, other: Self) -> Bool:
        return Self.before(other.value, self.value)

    def __eq__(self, other: Self) -> Bool:
        return not Self.before(self.value, other.value) and not Self.before(
            other.value, self.value
        )


struct PriorityQueue[T: Copyable & Deinitable, before: def(T, T) thin -> Bool](
    Copyable, Movable, Sized
):
    """Owning priority queue; before(a,b) means a must be popped before b.

    Supply a pure, non-raising strict weak ordering. Equivalent values have
    unspecified order. Values need not implement Comparable. Copies are
    independent when T has independent copy semantics. The top may be
    copied or borrowed read-only.
    O(C) backing storage for retained capacity C; copy costs O(C+n+1), move O(1).
    All bounds exclude user comparison, copy, move and destruction costs.
    """

    var _heap: BinaryHeap[_HeapValue[Self.T, Self.before]]

    def __init__(out self):
        """Create an empty queue in O(1)."""
        self._heap = BinaryHeap[_HeapValue[Self.T, Self.before]]()

    def __len__(self) -> Int:
        """Return the live count in O(1)."""
        return len(self._heap)

    def push(mut self, var value: Self.T):
        """Consume value; O(log(n+1)) amortized, O(n+1) on buffer growth."""
        self._heap.push(_HeapValue[Self.T, Self.before](value^))

    def insert(mut self, var value: Self.T):
        """Consume a value, as push does. O(log(n+1)) amortized."""
        self.push(value^)

    def peek(self) raises -> Self.T:
        """Return an independent top copy in O(1); empty raises Error."""
        return self.peek_ref().copy()

    def peek_ref(self) raises -> ref[self._heap.peek().value] Self.T:
        """Borrow the top read-only in O(1); empty raises.

        Finish using the reference before mutating, moving or destroying the queue.
        """
        if len(self) == 0:
            raise Error("priority queue is empty")
        return self._heap.peek().value

    def pop(mut self) raises -> Self.T:
        """Transfer top out in O(log(n+1)); empty raises before mutation."""
        if len(self) == 0:
            raise Error("priority queue is empty")
        var entry = self._heap.pop()
        return entry^.unwrap()

    def minimum(self) raises -> Self.T:
        """Copy the value ordered first in O(1), as peek does."""
        return self.peek()

    def extract_min(mut self) raises -> Self.T:
        """Transfer the value ordered first, as pop does. O(log(n+1))."""
        return self.pop()

    def clear(mut self):
        """Destroy all live values in O(n), retaining stdlib heap capacity."""
        self._heap.clear()
