"""Fixed-capacity, rejecting FIFO adapter over the stdlib circular deque."""
from std.collections.deque import Deque
from std.sys import size_of


struct BoundedQueue[T: Copyable & Deinitable](Copyable, Movable, Sized):
    """Owning FIFO with fixed logical capacity, including zero.

    No overwrite or buffer reallocation after construction, including clear.
    Element operations may allocate. Copies are independent if T copies are;
    the oldest value may be copied or borrowed read-only. O(C+1) backing
    storage; copy O(C+n+1), move O(1).
    Not a concurrent queue. Bounds assume constant-cost element operations.
    """

    var _data: Deque[Self.T]
    var _limit: Int

    def __init__(out self, capacity: Int) raises:
        """Allocate in O(C+1); reject negative or unrepresentable capacity."""
        comptime MAX_INT = ((1 << (size_of[Int]() * 8 - 2)) - 1) * 2 + 1
        if capacity < 0 or capacity >= MAX_INT // 2:
            raise Error("invalid bounded queue capacity")
        var slots = 1
        while slots <= capacity:
            slots *= 2
        comptime if size_of[Self.T]() > 0:
            if slots > MAX_INT // size_of[Self.T]():
                raise Error("bounded queue allocation is too large")
        self._limit = capacity
        self._data = Deque[Self.T](
            capacity=slots, min_capacity=slots, shrink=False
        )

    def __len__(self) -> Int:
        """Return live count in O(1)."""
        return len(self._data)

    def capacity(self) -> Int:
        """Return fixed logical capacity in O(1)."""
        return self._limit

    def is_full(self) -> Bool:
        """O(1); a zero-capacity queue is always full."""
        return len(self) == self._limit

    def push(mut self, value: Self.T) raises:
        """Copy borrowed value in O(1); full raises without consuming it."""
        if self.is_full():
            raise Error("bounded queue is full")
        self._data.append(value.copy())

    def peek(self) raises -> Self.T:
        """Return independent oldest-value copy in O(1); empty raises."""
        return self.peek_ref().copy()

    def peek_ref(self) raises -> ref[self._data[0]] Self.T:
        """Borrow the oldest value read-only in O(1); empty raises.

        Finish using the reference before mutating, moving or destroying the queue.
        """
        if len(self) == 0:
            raise Error("bounded queue is empty")
        return self._data[0]

    def pop(mut self) raises -> Self.T:
        """Transfer oldest value out in O(1); empty raises before mutation."""
        return self._data.popleft()

    def enqueue(mut self, value: Self.T) raises:
        """Copy a value to the back. Textbook name for push."""
        self.push(value)

    def dequeue(mut self) raises -> Self.T:
        """Transfer the oldest value out. Textbook name for pop."""
        return self.pop()

    def clear(mut self) raises:
        """Destroy live values in O(n), retaining allocation and capacity.

        Declared raises for the stdlib pop API; nonempty loop cannot underflow.
        """
        while len(self):
            _ = self._data.popleft()
