"""Single-producer handoff and bounded atomic reservations."""
from std.atomic import Atomic, Ordering
from std.collections import ImmSpan, MutSpan
from std.memory import ArcPointer, Pointer, ImmPointer, MutPointer
from std.memory import (
    Allocation,
    Layout,
    alloc,
    dealloc,
    unsafe_destroy_n,
    unsafe_uninit_copy_n,
    unsafe_uninit_move_n,
)
from std.sys import size_of, align_of


enum HandoffError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid capacity or initial count."""

    case invalid_capacity
    case invalid_initial


@inline(.always)
def _load(word: ImmPointer[UInt64, _]) -> UInt64:
    return Atomic[UInt64].load[ordering=Ordering.acquire](word)


@inline(.always)
def _store(word: MutPointer[UInt64, _], value: UInt64):
    Atomic[UInt64].store[ordering=Ordering.release](word, value)


@inline(.always)
def _cas(
    word: MutPointer[UInt64, _], mut expected: UInt64, desired: UInt64
) -> Bool:
    return Atomic[UInt64].compare_exchange[
        .uint64,
        success_ordering=Ordering.acquire_release,
        failure_ordering=Ordering.acquire,
    ](word, expected, desired)


struct _Ring[T: Movable & Deinitable](Movable):
    # The half-open modular interval [retired, published) contains
    # the live values between calls. No handle can resize the storage.
    var published: UInt64
    var retired: UInt64
    var slots: Allocation[Self.T]

    def __init__(out self, n: Int):
        self.published = 0
        self.retired = 0
        self.slots = alloc(Layout[Self.T](length=n))

    def __deinit__(deinit self):
        # SAFETY: ArcPointer has released both handles. Exactly the
        # unread suffix is live, split into at most two runs.
        var start = Int(_load(Pointer(to=self.retired)))
        var end = Int(_load(Pointer(to=self.published)))
        if start > end:
            unsafe_destroy_n(
                self.slots.unsafe_ptr().unsafe_offset(start),
                len(self.slots) - start,
            )
            start = 0
        unsafe_destroy_n(
            self.slots.unsafe_ptr().unsafe_offset(start), end - start
        )
        dealloc(self.slots^)


@inline(.always)
def _advance(i: Int, last: Int) -> Int:
    return 0 if i == last else i + 1


struct SPSCSender[T: Movable & Deinitable](Movable):
    """Unique sending end of spsc_queue. Operate from one producer.

    A successful push publishes the value before updating the index.
    A full queue returns ownership to the caller. The receiver can
    be on another thread. Transfer only thread-safe payloads.
    """

    var _shared: ArcPointer[_Ring[Self.T]]
    var _capacity: Int
    var _next: Int

    def __init__(
        out self, *, _shared: ArcPointer[_Ring[Self.T]], _capacity: Int
    ):
        self._shared = _shared
        self._capacity = _capacity
        self._next = 0

    def capacity(self) -> Int:
        """Return the fixed number of usable slots."""
        return self._capacity

    def writable(self) -> Int:
        """Acquire the current free space. More can become available."""
        var read = Int(_load(Pointer(to=self._shared[].retired)))
        if read > self._next:
            return read - self._next - 1
        return self._capacity - (self._next - read)

    def push(mut self, var value: Self.T) -> Optional[Self.T]:
        """Publish in O(1). Return None on success or the rejected value."""
        var after = _advance(self._next, self._capacity)
        if after == Int(_load(Pointer(to=self._shared[].retired))):
            return Optional[Self.T](value^)
        # SAFETY: after differs from the acquired read position.
        # This slot is free and belongs to the producer until release.
        self._shared[].slots.unsafe_ptr().unsafe_offset(
            self._next
        ).unsafe_write(value^)
        self._next = after
        _store(Pointer(to=self._shared[].published), UInt64(after))
        return None

    def push_many(
        mut self, items: ImmSpan[Self.T, _]
    ) -> Int where conforms_to(Self.T, Copyable):
        """Copy the fitting prefix and publish once. Return its length k.

        O(k+1) work and O(1) scratch beyond payload copies.
        """
        var n = min(len(items), self.writable())
        if n:
            var pos = self._next
            var tail = self._capacity + 1 - pos
            var first = min(tail, n)
            # SAFETY: the acquired count bounds both free runs.
            # The input cannot alias private uninitialized storage.
            var slots = self._shared[].slots.unsafe_ptr()
            unsafe_uninit_copy_n[overlapping=False](
                dest=slots.unsafe_offset(pos),
                src=items.unsafe_ptr(),
                count=first,
            )
            if first < n:
                unsafe_uninit_copy_n[overlapping=False](
                    dest=slots,
                    src=items.unsafe_ptr().unsafe_offset(first),
                    count=n - first,
                )
            self._next = pos + n if n < tail else n - first
            _store(Pointer(to=self._shared[].published), UInt64(self._next))
        return n


struct SPSCReceiver[T: Movable & Deinitable](Movable):
    """Unique receiving end of spsc_queue. Operate from one consumer."""

    var _shared: ArcPointer[_Ring[Self.T]]
    var _capacity: Int
    var _next: Int

    def __init__(
        out self, *, _shared: ArcPointer[_Ring[Self.T]], _capacity: Int
    ):
        self._shared = _shared
        self._capacity = _capacity
        self._next = 0

    def capacity(self) -> Int:
        """Return the fixed number of usable slots."""
        return self._capacity

    def readable(self) -> Int:
        """Acquire the current readable length. More items may arrive."""
        var write = Int(_load(Pointer(to=self._shared[].published)))
        if write >= self._next:
            return write - self._next
        return self._capacity - self._next + 1 + write

    def pop(mut self) -> Optional[Self.T]:
        """Take the oldest value in O(1). Return None on an empty queue."""
        if self._next == Int(_load(Pointer(to=self._shared[].published))):
            return None
        # SAFETY: publication covers this initialized slot. The
        # producer cannot reuse it until the release below.
        var item = (
            self._shared[]
            .slots.unsafe_ptr()
            .unsafe_offset(self._next)
            .unsafe_take_pointee()
        )
        self._next = _advance(self._next, self._capacity)
        _store(Pointer(to=self._shared[].retired), UInt64(self._next))
        return Optional[Self.T](item^)

    def pop_many(mut self, dst: MutSpan[Self.T, _]) -> Int:
        """Replace only the readable prefix, then release the slots once.

        Return the number moved. O(k+1) work for k elements and O(1)
        scratch, excluding destruction of the previous destination values.
        """
        var n = min(len(dst), self.readable())
        if n:
            var pos = self._next
            var tail = self._capacity + 1 - pos
            var first = min(tail, n)
            # SAFETY: both runs are live until moved. No references
            # to slots escape, so dst is disjoint. Both non-raising
            # moves together reinitialize every destroyed element.
            var slots = self._shared[].slots.unsafe_ptr()
            var output = dst.unsafe_ptr()
            unsafe_destroy_n(output, n)
            unsafe_uninit_move_n[overlapping=False](
                dest=output, src=slots.unsafe_offset(pos), count=first
            )
            if first < n:
                unsafe_uninit_move_n[overlapping=False](
                    dest=output.unsafe_offset(first), src=slots, count=n - first
                )
            self._next = pos + n if n < tail else n - first
            _store(Pointer(to=self._shared[].retired), UInt64(self._next))
        return n


def spsc_queue[
    T: Movable & Deinitable
](capacity: Int) raises HandoffError -> Tuple[SPSCSender[T], SPSCReceiver[T]]:
    """Create distinct handles for one producer and one consumer.

    Require positive capacity. Allocate capacity+1 slots in one
    allocation of O(n) space. The last handle releases any remaining payloads.
    Neither endpoint waits or starts workers. See docs/handoff.md.
    """
    comptime assert size_of[T]() > 0, "payloads must occupy storage"
    if (
        capacity <= 0
        or capacity >= (Int.max - (align_of[T]() - 1)) // size_of[T]()
    ):
        raise HandoffError.invalid_capacity
    var shared = ArcPointer(_Ring[T](capacity + 1))
    return (
        SPSCSender[T](_shared=shared, _capacity=capacity),
        SPSCReceiver[T](_shared=shared, _capacity=capacity),
    )


struct _Mailbox[T: Movable & Deinitable](Movable):
    var published: UInt64
    var slots: List[Optional[Self.T]]

    def __init__(out self):
        self.published = 2
        self.slots = List[Optional[Self.T]](capacity=3)
        for _ in range(3):
            self.slots.append(None)


comptime _UNREAD = UInt64(4)
comptime _INDEX = UInt64(3)


struct LatestWriter[T: Movable & Deinitable](Movable):
    """Single writer for spsc_value. New values can replace unread ones."""

    var _shared: ArcPointer[_Mailbox[Self.T]]
    var _spare: Int

    def __init__(out self, *, _shared: ArcPointer[_Mailbox[Self.T]]):
        self._shared = _shared
        self._spare = 0

    def publish(mut self, var value: Self.T):
        """Publish by exchanging slot ownership. Drop any superseded value.

        O(1) work per compare-exchange attempt. No per-call allocation.
        """
        self._shared[].slots[self._spare] = Optional[Self.T](value^)
        var desired = UInt64(self._spare) | _UNREAD
        var previous = _load(Pointer(to=self._shared[].published))
        while not _cas(Pointer(to=self._shared[].published), previous, desired):
            pass
        self._spare = Int(previous & _INDEX)
        if previous & _UNREAD:
            self._shared[].slots[self._spare] = None


struct LatestReader[T: Movable & Deinitable](Movable):
    """Single reader for spsc_value. Each update can be read at most once."""

    var _shared: ArcPointer[_Mailbox[Self.T]]
    var _spare: Int

    def __init__(out self, *, _shared: ArcPointer[_Mailbox[Self.T]]):
        self._shared = _shared
        self._spare = 1

    def take(mut self) -> Optional[Self.T]:
        """Take the latest unread value, or None if there is none.

        Each compare-exchange attempt costs O(1). A writer can make
        this call retry. No slot is inspected before acquiring it.
        """
        var previous = _load(Pointer(to=self._shared[].published))
        while previous & _UNREAD:
            if _cas(
                Pointer(to=self._shared[].published),
                previous,
                UInt64(self._spare),
            ):
                self._spare = Int(previous & _INDEX)
                return Optional[Self.T](
                    self._shared[].slots[self._spare].take()
                )
        return None


def spsc_value[
    T: Movable & Deinitable
]() -> Tuple[LatestWriter[T], LatestReader[T]]:
    """Create a three-slot latest-value channel, initially empty.

    Keep one handle per side and use thread-safe payloads. Storage
    lives through the final handle. No implicit worker or callback.
    """
    var shared = ArcPointer(_Mailbox[T]())
    return (LatestWriter[T](_shared=shared), LatestReader[T](_shared=shared))


struct BoundedCounter(ImplicitlyCopyable):
    """Atomic UInt64 counter with a fixed maximum. Copies share state.

    Each update takes O(1) per attempt and retries on contention.
    A reservation is an offset in the current count. Offsets can
    be reused after release. Use separate storage for item lifetimes.
    """

    var _word: ArcPointer[UInt64]
    var _limit: UInt64

    def __init__(
        out self, limit: UInt64, *, initial: UInt64 = 0
    ) raises HandoffError:
        """Start with any count at most limit."""
        if initial > limit:
            raise HandoffError.invalid_initial
        self._word = ArcPointer(initial)
        self._limit = limit

    def load(self) -> UInt64:
        """Acquire the current count."""
        return _load(Pointer(to=self._word[]))

    def try_reserve(self, n: UInt64 = 1) -> Optional[UInt64]:
        """Reserve n units and return the previous count, or None if full."""
        var old = self.load()
        while True:
            if n > self._limit - old:
                return None
            if _cas(Pointer(to=self._word[]), old, old + n):
                return old

    def fetch_add_saturating(self, n: UInt64) -> UInt64:
        """Increase by at most n, returning the previous value."""
        var old = self.load()
        while True:
            var delta = min(n, self._limit - old)
            if _cas(Pointer(to=self._word[]), old, old + delta):
                return old

    def release(self, n: UInt64 = 1) -> Bool:
        """Subtract n unless that would underflow. Return success."""
        var old = self.load()
        while True:
            if n > old:
                return False
            if _cas(Pointer(to=self._word[]), old, old - n):
                return True
