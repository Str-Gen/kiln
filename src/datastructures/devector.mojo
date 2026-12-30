"""A contiguous double-ended vector. See docs/blue1/devector.md."""
from .circular_buffer import CircularBuffer


struct DeVector[T: Movable & Deinitable](Movable, Sized):
    """Use only the non-wrapping subset of CircularBuffer states."""

    var _buffer: CircularBuffer[Self.T]

    def __init__(out self) raises:
        self._buffer = CircularBuffer[Self.T](0)

    def __len__(self) -> Int:
        return len(self._buffer)

    def capacity(self) -> Int:
        return self._buffer.capacity()

    def __getitem__(ref self, i: Int) raises -> ref[self._buffer[0]] Self.T:
        return self._buffer[i]

    def _center(mut self, c: Int) raises:
        var next = CircularBuffer[Self.T](c)
        # Empty storage has no live elements, so we can choose its start.
        next._head = (c - len(self)) // 2
        while len(self):
            _ = next.append(self._buffer.popleft())
        self._buffer = next^

    def reserve(mut self, c: Int) raises:
        """Reserve total slots and center on growth. O(1+n) moves."""
        if c < 0:
            raise Error("negative capacity")
        if c > self.capacity():
            self._center(c)

    def _room(mut self) raises:
        var c = self.capacity()
        if c < 4 or len(self) > c // 2:
            if c > Int.max // 2:
                raise Error("capacity overflow")
            c = max(4, c * 2)
        self._center(c)

    def append(mut self, var value: Self.T) raises:
        """Consume at back in amortized constant time."""
        if self._buffer._head + len(self) == self.capacity():
            self._room()
        _ = self._buffer.append(value^)

    def appendleft(mut self, var value: Self.T) raises:
        """Consume at front in amortized constant time."""
        if self._buffer._head == 0:
            self._room()
        _ = self._buffer.appendleft(value^)

    def pop(mut self) raises -> Self.T:
        return self._buffer.pop()

    def popleft(mut self) raises -> Self.T:
        return self._buffer.popleft()

    def enqueue(mut self, var value: Self.T) raises:
        """Consume at the back. Textbook queue name for append."""
        self.append(value^)

    def dequeue(mut self) raises -> Self.T:
        """Transfer the first value. Textbook queue name for popleft."""
        return self.popleft()
