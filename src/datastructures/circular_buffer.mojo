"""A rolling history with ownership-preserving eviction at either end."""

from std.builtin.rebind import downcast
from std.iter import Iterable, Iterator, StopIteration
from std.memory import MaybeUninit
from std.memory.alloc import Allocation, dealloc
from std.sys import size_of
from std.sys.info import simd_byte_width


@fieldwise_init
struct _RingIterator[mut: Bool, //, T: Movable, origin: Origin[mut=mut]](
    Movable
):
    var _slots: Span[MaybeUninit[Self.T], Self.origin]
    var _index: Int
    var _remaining: Int

    def __next__(mut self) raises StopIteration -> ref[Self.origin] Self.T:
        if not self._remaining:
            raise StopIteration()
        var i = self._index
        self._index += 1
        if self._index == len(self._slots):
            self._index = 0
        self._remaining -= 1
        # The iterator covers exactly the live run, starting at the head.
        return self._slots[i].unsafe_assume_init()


@fieldwise_init
struct _CopyableRingIterator[
    mut: Bool, //, T: Copyable & Deinitable, origin: Origin[mut=mut]
](Iterator, Movable):
    # Iterator's owned Element conformance needs Copyable, even though
    # __next__ returns a reference in the loop.
    comptime Element = Self.T
    var _inner: _RingIterator[Self.T, Self.origin]

    def __next__(mut self) raises StopIteration -> ref[Self.origin] Self.T:
        return self._inner.__next__()

    def bounds(self) -> Tuple[Int, Optional[Int]]:
        return self._inner._remaining, {self._inner._remaining}


struct CircularBuffer[T: Movable & Deinitable](
    Copyable where conforms_to(T, Copyable),
    Iterable where conforms_to(T, Copyable),
    Movable,
    Sized,
):
    """Own a fixed ring. Full insertion transfers the opposite end out.

    Exactly len(self) consecutive slots starting at the head, wrapping at
    capacity, are live. Finish using references, spans and iterators before
    structural mutation, transfer or destruction. O(capacity+1) space.
    """

    comptime _Elements[owner: Origin] = owner._get_owned_interior["element"]
    comptime IteratorType[
        iterable_mut: Bool, //, iterable_origin: Origin[mut=iterable_mut]
    ]: Iterator = _CopyableRingIterator[
        downcast[Self.T, Copyable & Deinitable], Self._Elements[iterable_origin]
    ]

    var _storage: Allocation[Self.T]
    var _head: Int
    var _len: Int

    @staticmethod
    def _allocate(capacity: Int) -> Allocation[Self.T]:
        # Take an empty List's exact reservation. At zero this supplies a
        # non-owning empty layout without asking the allocator for zero bytes.
        var reserved = List[Self.T](capacity=capacity)
        return reserved.unsafe_take_allocation()

    def __init__(out self, capacity: Int) raises:
        """Reserve C slots once. Raise for negative C or byte-size overflow."""
        comptime MAX_INT = (1 << (size_of[Int]() * 8 - 1)) - 1
        if capacity < 0 or capacity > MAX_INT // max(1, size_of[Self.T]()):
            raise Error("invalid circular buffer capacity")
        self._storage = Self._allocate(capacity)
        self._head = 0
        self._len = 0

    def __init__(out self, *, deinit move: Self):
        """Transfer storage in O(1), without moving any element."""
        self._storage = move._storage^
        self._head = move._head
        self._len = move._len

    def __init__(out self, *, copy: Self) where conforms_to(Self.T, Copyable):
        """Preserve capacity, copying n values into fresh storage in O(n+1)."""
        var snapshot = copy._snapshot(copy.capacity())
        # Take ownership of exactly the copied live prefix. The remaining
        # reservation stays uninitialized, as in an empty buffer.
        self._storage = snapshot.unsafe_take_allocation()
        self._head = 0
        self._len = len(copy)

    def __deinit__(deinit self):
        """Drop all live values and release the allocation in O(n+1)."""
        self.clear()
        if self.capacity():
            dealloc(self._storage^)
        else:
            # A zero layout from List has no allocation to free.
            _ = self._storage^.unsafe_leak()

    def __len__(self) -> Int:
        """O(1) live count, zero when empty."""
        return self._len

    def capacity(self) -> Int:
        """O(1) fixed slot count, possibly zero."""
        return len(self._storage)

    def _physical(self, i: Int) -> Int:
        # 0 <= i < C. Add only when the sum is below C.
        var remaining = self.capacity() - self._head
        if i < remaining:
            return self._head + i
        return i - remaining

    def _advance(mut self):
        self._head += 1
        if self._head == self.capacity():
            self._head = 0

    def append(mut self, var value: Self.T) -> Optional[Self.T]:
        """O(1) push right. Return displaced left, input at C=0, else None."""
        return self._push[False](value^)

    def appendleft(mut self, var value: Self.T) -> Optional[Self.T]:
        """O(1) push left. Return displaced right, input at C=0, else None."""
        return self._push[True](value^)

    def enqueue(mut self, var value: Self.T) -> Optional[Self.T]:
        """Push right. Textbook queue name for append.

        A full buffer accepts the value and returns the displaced oldest one.
        """
        return self.append(value^)

    def dequeue(mut self) raises -> Self.T:
        """Transfer the oldest value. Textbook queue name for popleft."""
        return self.popleft()

    def _push[left: Bool](mut self, var value: Self.T) -> Optional[Self.T]:
        var cap = self.capacity()
        if cap == 0:
            return Optional[Self.T](value^)
        var full = self._len == cap
        var position: Int
        comptime if left:
            self._head = cap - 1 if self._head == 0 else self._head - 1
            position = self._head
        else:
            if full:
                position = self._head
                self._advance()
            else:
                position = self._physical(self._len)
        var result: Optional[Self.T] = None
        # A full ring wraps onto exactly the opposite end. Taking that
        # live value first leaves the same empty destination as a free push.
        if full:
            result = Optional[Self.T](
                self._storage.unsafe_ptr()
                .unsafe_offset(position)
                .unsafe_take_pointee()
            )
        else:
            self._len += 1
        self._storage.storage()[position].unsafe_write(value^)
        return result^

    def pop(mut self) raises -> Self.T:
        """O(1) transfer of the last value. Empty raises unchanged."""
        if not self._len:
            raise Error("empty circular buffer")
        return self._pop_nonempty()

    def _pop_nonempty(mut self) -> Self.T:
        self._len -= 1
        # The former last slot is live and is leaving the ring.
        return (
            self._storage.unsafe_ptr()
            .unsafe_offset(self._physical(self._len))
            .unsafe_take_pointee()
        )

    def popleft(mut self) raises -> Self.T:
        """O(1) transfer of the first value. Empty raises unchanged."""
        if not self._len:
            raise Error("empty circular buffer")
        return self._popleft_nonempty()

    def _popleft_nonempty(mut self) -> Self.T:
        var position = self._head
        self._advance()
        self._len -= 1
        # The former head is live and is leaving the ring.
        return (
            self._storage.unsafe_ptr()
            .unsafe_offset(position)
            .unsafe_take_pointee()
        )

    def _slots(
        ref self,
    ) -> Span[MaybeUninit[Self.T], Self._Elements[origin_of(self)]]:
        # SAFETY: self exclusively owns the allocation. Expose one interior
        # origin for all borrows, including the Iterable associated type.
        return self._storage.storage().unsafe_origin_cast[
            Self._Elements[origin_of(self)]
        ]()

    def __getitem__(
        ref self, index: Int
    ) raises -> ref[Self._Elements[origin_of(self)]] Self.T:
        """O(1) element borrow with owner mutability. Require 0 <= index < n."""
        if index < 0 or index >= self._len:
            raise Error("circular buffer index out of range")
        return self._slots()[self._physical(index)].unsafe_assume_init()

    def chunks(
        self,
    ) -> Tuple[
        Span[Self.T, Self._Elements[origin_of(self)]],
        Span[Self.T, Self._Elements[origin_of(self)]],
    ]:
        """O(1) disjoint read-only spans in order. Either may be empty."""
        var slots = self._slots()
        var first = min(self._len, len(slots) - self._head)
        # Exactly these two disjoint runs hold live values.
        return (
            slots[self._head : self._head + first].unsafe_assume_init(),
            slots[: self._len - first].unsafe_assume_init(),
        )

    def __iter__(
        ref self,
    ) -> Self.IteratorType[origin_of(self)] where conforms_to(Self.T, Copyable):
        """Borrow front to back in O(n+1) total with O(1) scratch."""
        return {{self._slots(), self._head, self._len}}

    def __iter__(
        ref self,
    ) -> _RingIterator[
        Self.T, Self._Elements[origin_of(self)]
    ] where not conforms_to(Self.T, Copyable):
        """Borrow front to back in O(n+1) total with O(1) scratch."""
        return {self._slots(), self._head, self._len}

    def to_list(self) -> List[Self.T] where conforms_to(Self.T, Copyable):
        """Copy in logical order in O(n+1) time and space, empty allowed."""
        return self._snapshot(self._len)

    def _snapshot(
        self, capacity: Int
    ) -> List[Self.T] where conforms_to(Self.T, Copyable):
        var result = List[Self.T](capacity=capacity)
        # A tiny snapshot can cost less than setting up two bulk copies.
        # Allow three vector widths per potential run before switching.
        comptime BULK_MIN = 6 * simd_byte_width() // max(1, size_of[Self.T]())
        if self._len < BULK_MIN:
            for value in self:
                result.append(value.copy())
            return result^
        var first, second = self.chunks()
        # The reserved destination is disjoint. List.extend copies trivial
        # runs in bulk and respects element copy constructors otherwise.
        result.extend(first)
        if len(second):
            result.extend(second)
        return result^

    def clear(mut self):
        """Destroy n values in O(n+1), retaining all storage. Empty is OK."""
        var slots = self._slots()
        var first = min(self._len, len(slots) - self._head)
        # The two runs contain every initialized element exactly once.
        slots[
            self._head : self._head + first
        ].unsafe_assume_init().unsafe_deinit_elements()
        slots[: self._len - first].unsafe_assume_init().unsafe_deinit_elements()
        self._len = 0
        self._head = 0

    def linearize(mut self):
        """Make the second chunk empty, preserving order and capacity.

        Finish borrows first. O(1) if contiguous, otherwise O(n) moves
        and O(n) scratch. No payload copies. Empty is unchanged.
        """
        if self._len <= self.capacity() - self._head:
            return
        var tmp = List[Self.T](capacity=self._len)
        # Drain in reverse, then reverse again. All pops are nonempty
        # and the restored prefix fits without eviction.
        while self._len:
            tmp.append(self._pop_nonempty())
        self._head = 0
        while len(tmp):
            _ = self.append(tmp.pop())

    def rotate(mut self, steps: Int = 1):
        """Rotate right for positive steps and left for negative steps.

        Empty and singleton rings are unchanged. End borrows first.
        Full rings take O(1). Otherwise move the shorter run in O(1+d)
        time for length d. O(1) scratch with no allocation or destruction.
        """
        if self._len < 2:
            return
        var right = steps % self._len
        if not right:
            return
        var left = self._len - right
        if self._len == self.capacity():
            self._head = self._physical(left)
            return
        if left <= right:
            for _ in range(left):
                self._shift[False]()
        else:
            for _ in range(right):
                self._shift[True]()

    def _shift[right: Bool](mut self):
        # SAFETY: 0 < len < capacity. Transfer an initialized end into
        # the gap just beyond the other end. The old source becomes
        # the next gap and the new head describes exactly len live slots.
        var src = self._head
        var dst: Int
        comptime if right:
            src = self._physical(self._len - 1)
            dst = self._physical(self.capacity() - 1)
            self._head = dst
        else:
            dst = self._physical(self._len)
            self._advance()
        var base = self._storage.unsafe_ptr()
        # The offsets differ by len modulo capacity, so the two
        # locations are distinct. The disjoint borrow ends in this call.
        base.unsafe_offset(dst).unsafe_origin_cast[
            MutUntrackedOrigin
        ]().unsafe_write_move_from(base.unsafe_offset(src))
