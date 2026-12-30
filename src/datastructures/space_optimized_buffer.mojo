"""A bounded deque with a variable reservation and a fixed allocation floor."""

from std.sys import size_of
from .circular_buffer import CircularBuffer


struct SpaceOptimizedBuffer[T: Movable & Deinitable](
    Copyable where conforms_to(T, Copyable), Movable, Sized
):
    """Own a ring that grows on demand and contracts after removals.

    End operations take amortized O(1), with O(n+1) work on a resize.
    Storage is O(reserved_capacity+1). Finish borrows before structural
    changes or moves. Moving transfers ownership without moving elements.
    A copy duplicates the live values and preserves both capacities.
    """

    var _limit: Int
    var _floor: Int
    var _buffer: CircularBuffer[Self.T]

    def __init__(out self, capacity: Int, *, min_capacity: Int = 0) raises:
        """Reserve only the floor. Require 0 <= floor <= capacity and a representable byte count.
        """
        if capacity < 0 or capacity > Int.max // max(1, size_of[Self.T]()):
            raise Error("invalid circular buffer capacity")
        if min_capacity < 0 or min_capacity > capacity:
            raise Error("invalid minimum capacity")
        self._limit = capacity
        self._floor = min_capacity
        self._buffer = CircularBuffer[Self.T](min_capacity)

    def __len__(self) -> Int:
        """Number of live elements in O(1)."""
        return len(self._buffer)

    def capacity(self) -> Int:
        """Logical limit on live elements, in O(1)."""
        return self._limit

    def min_capacity(self) -> Int:
        """Minimum number of reserved slots, in O(1)."""
        return self._floor

    def reserved_capacity(self) -> Int:
        """Current number of allocated slots, including live slots, in O(1)."""
        return self._buffer.capacity()

    def __getitem__(
        ref self, index: Int
    ) raises -> ref[
        CircularBuffer[Self.T]._Elements[origin_of(self._buffer)]
    ] Self.T:
        """Borrow by logical position in O(1). Require 0 <= index < len(self).
        """
        return self._buffer[index]

    def _double(self, n: Int) -> Int:
        return self._limit if n > self._limit // 2 else 2 * n

    def _resize(mut self, capacity: Int, n: Int) raises:
        # Keep a fifth of the candidate free where possible. Subtraction
        # and clipped doubling avoid overflow near the maximum size.
        var target = (
            self._double(capacity) if n
            >= capacity - capacity // 5 else capacity
        )
        if target == self.reserved_capacity():
            return
        var next = CircularBuffer[Self.T](target)
        while len(self._buffer):
            _ = next.appendleft(self._buffer._pop_nonempty())
        self._buffer = next^

    def _grow(mut self) raises:
        var cap = self.reserved_capacity()
        if cap < self._limit and len(self) == cap:
            var larger = 1 if cap == 0 else self._double(cap)
            self._resize(larger, cap + 1)

    def _shrink(mut self) raises:
        var cap = self.reserved_capacity()
        while cap > self._floor and cap // 3 >= len(self):
            cap = max(self._floor, cap // 2)
        self._resize(cap, len(self))

    def append(mut self, var value: Self.T) raises -> Optional[Self.T]:
        """Push right. Return the left victim if full, the input at zero, else None.
        """
        self._grow()
        return self._buffer.append(value^)

    def appendleft(mut self, var value: Self.T) raises -> Optional[Self.T]:
        """Push left. Return the right victim if full, the input at zero, else None.
        """
        self._grow()
        return self._buffer.appendleft(value^)

    def pop(mut self) raises -> Self.T:
        """Move out the last value. Empty raises before changing the reservation.
        """
        var value = self._buffer.pop()
        self._shrink()
        return value^

    def popleft(mut self) raises -> Self.T:
        """Move out the first value. Empty raises before changing the reservation.
        """
        var value = self._buffer.popleft()
        self._shrink()
        return value^

    def enqueue(mut self, var value: Self.T) raises -> Optional[Self.T]:
        """Push right. Textbook queue name for append.

        A full buffer accepts the value and returns the displaced oldest one.
        """
        return self.append(value^)

    def dequeue(mut self) raises -> Self.T:
        """Move out the oldest value. Textbook queue name for popleft."""
        return self.popleft()

    def clear(mut self) raises:
        """Destroy n values and restore the minimum reservation in O(n+1)."""
        self._buffer.clear()
        self._resize(self._floor, 0)
