"""Bounded circular storage for unique, address-stable owners."""

from std.memory import OwnedPointer
from .circular_buffer import CircularBuffer
from .pointer_container import PointerContainerError, PointerVector


struct PointerCircularBuffer[T: Deinitable](Movable, Sized):
    """Own separately allocated payloads in fixed circular storage.

    Only owners move. End borrows before structural edits, moves
    or destruction. O(capacity+1) slots in addition to the payloads.
    Move in O(1), drop in O(n+1) plus payload destruction.
    """

    var _items: CircularBuffer[OwnedPointer[Self.T]]

    def __init__(out self, capacity: Int) raises:
        """Reserve empty slots once. Raise for negative capacity or size overflow.
        """
        self._items = CircularBuffer[OwnedPointer[Self.T]](capacity)

    def capacity(self) -> Int:
        """Return the fixed number of slots, possibly zero, in O(1)."""
        return self._items.capacity()

    def __len__(self) -> Int:
        """Return the number of resident owners in O(1)."""
        return len(self._items)

    def __getitem__(ref self, i: Int) raises -> ref[self._items[0][]] Self.T:
        """Borrow the payload in O(1), raising unless 0 <= i < len(self)."""
        return self._items[i][]

    def append(
        mut self, var owner: OwnedPointer[Self.T]
    ) -> Optional[OwnedPointer[Self.T]]:
        """Push right in O(1). Return evicted left, input at zero, or None."""
        return self._items.append(owner^)

    def appendleft(
        mut self, var owner: OwnedPointer[Self.T]
    ) -> Optional[OwnedPointer[Self.T]]:
        """Push left in O(1). Return evicted right, input at zero, or None."""
        return self._items.appendleft(owner^)

    def pop(mut self) raises -> OwnedPointer[Self.T]:
        """Transfer the rightmost owner in O(1). Raise unchanged on empty."""
        return self._items.pop()

    def popleft(mut self) raises -> OwnedPointer[Self.T]:
        """Transfer the leftmost owner in O(1). Raise unchanged on empty."""
        return self._items.popleft()

    def clear(mut self):
        """Free all objects in O(n+1) plus destructors. Keep capacity."""
        self._items.clear()

    def transfer(
        mut self, mut source: Self, count: Int
    ) raises PointerContainerError -> PointerVector[Self.T]:
        """Append a source prefix, returning displaced owners leftmost first.

        Require distinct rings and 0 <= count <= len(source), checked
        before changes. O(1+count) time, constant for a whole source
        into an empty ring of equal capacity. O(1) scratch beyond output.
        """
        return self._transfer[False](source, count)

    def transferleft(
        mut self, mut source: Self, count: Int
    ) raises PointerContainerError -> PointerVector[Self.T]:
        """Prepend a source suffix, returning displaced owners rightmost first.

        Preserve relative order of the moved run. Same bounds and
        preconditions as transfer. Zero moves nothing in either direction.
        """
        return self._transfer[True](source, count)

    def _transfer[
        left: Bool
    ](
        mut self, mut source: Self, count: Int
    ) raises PointerContainerError -> PointerVector[Self.T]:
        if count < 0 or count > len(source):
            raise PointerContainerError.invalid_range
        var result = PointerVector[Self.T]()
        if not count:
            return result^
        if (
            not len(self)
            and count == len(source)
            and self.capacity() == source.capacity()
        ):
            swap(self._items, source._items)
            return result^
        # The result cannot exceed count, hence fits in a list of the
        # same element type as the source slots. No payload moves.
        result._items.reserve(max(0, count - (self.capacity() - len(self))))
        for _ in range(count):
            # The checked source length guarantees a live owner at each step.
            # Keep ownership explicit across branches. A conditional
            # expression over these Optional owners can release a
            # transferred value prematurely with the pinned compiler.
            var old: Optional[OwnedPointer[Self.T]]
            comptime if left:
                old = self.appendleft(source._items._pop_nonempty())
            else:
                old = self.append(source._items._popleft_nonempty())
            if old:
                result.adopt(old.take())
        return result^

    def rotate(mut self, steps: Int = 1):
        """Rotate right for positive steps and left for negative steps.

        Empty rings are unchanged. O(1) if full, otherwise O(1+d)
        for shorter displacement d. O(1) scratch. No payload moves.
        """
        self._items.rotate(steps)

    def clone_with(
        self, duplicate: Some[def(Self.T) raises -> OwnedPointer[Self.T]]
    ) raises -> Self:
        """Clone in logical order into a fresh ring of the same capacity.

        The policy must return a fresh owner per payload. No calls on
        empty input. On failure release the completed prefix and propagate
        the error. Keep source intact and retain external callback effects.
        O(n+1) time plus allocation and policy costs, O(1) extra scratch.
        """
        var result = Self(self.capacity())
        for i in range(len(self)):
            # i is below source length, hence an empty slot is available.
            _ = result.append(duplicate(self[i]))
        return result^

    def clone(self) raises -> Self where conforms_to(Self.T, Copyable):
        """Use ordinary payload copies in fresh owners. Same costs as clone_with.
        """

        def duplicate(value: Self.T) raises -> OwnedPointer[Self.T]:
            return OwnedPointer[Self.T](
                init_with=lambda () -> Self.T: value.copy()
            )

        return self.clone_with(duplicate)
