"""Owned blocks of reusable contiguous byte runs and movable objects."""
from std.bit import count_trailing_zeros
from std.sys import size_of
from .slot_arena import SlotArena, SlotKey


enum PoolError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid request, invalidated identity or unrepresentable capacity."""

    case invalid_count
    case stale_or_foreign
    case exhausted


@fieldwise_init
struct PoolKey(Copyable, Equatable, Movable):
    """Opaque identity for one allocation. Copy and compare in O(1).

    A key retains only the arena identity, never the pool or the
    payload. Use keys exactly as returned. Releasing another allocation
    or moving the owner does not invalidate this key.
    """

    var _block: SlotKey
    var _start: Int
    var _count: Int
    var _ticket: Int

    def slots(self) -> Int:
        """Return the original number of slots, even after release."""
        return self._count

    def __eq__(self, other: Self) -> Bool:
        """Compare identities without testing liveness."""
        return (
            self._ticket == other._ticket
            and self._block == other._block
            and self._start == other._start
            and self._count == other._count
        )


def _mask(count: Int) -> UInt64:
    # Called only with 1...64.
    return UInt64.max >> UInt64(64 - count)


def _runs(var available: UInt64, count: Int) -> UInt64:
    # A set bit marks a run of at least width free slots. Double
    # coverage at each shift. Overlap the last two spans if needed.
    var width = 1
    while width * 2 <= count:
        available &= available >> UInt64(width)
        width *= 2
    return available & (available >> UInt64(count - width))


def _longest_run(available: UInt64) -> Int:
    """Return the length of the longest run of set bits.

    level[j] marks the starts of runs of at least 2**j. Extend one run from
    the highest nonempty level down, in at most ten word steps.
    """
    if not available:
        return 0
    if available == UInt64.max:
        return 64
    var level = Array[UInt64, 6](fill=0)
    level[0] = available
    var top = 0
    while top < 5:
        var wider = level[top] & (level[top] >> UInt64(1 << top))
        if not wider:
            break
        top += 1
        level[top] = wider
    var starts = level[top]
    var length = 1 << top
    for j in range(top - 1, -1, -1):
        var wider = starts & (level[j] >> UInt64(length))
        if wider:
            starts = wider
            length += 1 << j
    return length


trait _Storage(Deinitable, Movable):
    def __init__(out self):
        ...


@fieldwise_init
struct _Block[P: _Storage](Movable):
    var storage: Self.P
    var free: UInt64
    var starts: List[UInt64]
    # Position in the list of blocks with this fit. A full block has fit 0
    # and is in no list.
    var fit: Int
    var prev: Int
    var next: Int


struct _Blocks[P: _Storage, slots: Int, single: Bool = False](Movable):
    """Blocks segregated by the longest run each can still serve.

    With single, all requests are for one slot and one list is enough.
    """

    var pages: SlotArena[_Block[Self.P]]
    # Doubly linked lists by fit. Bit f-1 of ready marks a nonempty list f.
    var heads: Array[Int, Self.slots + 1]
    var ready: UInt64
    var serial: Int
    var occupied: Int
    var runs: Int

    def __init__(out self):
        comptime assert (
            1 <= Self.slots <= 64
        ), "block must contain 1 to 64 slots"
        self.pages = SlotArena[_Block[Self.P]]()
        self.heads = Array[Int, Self.slots + 1](fill=-1)
        self.ready = 0
        self.serial = 0
        self.occupied = 0
        self.runs = 0

    def contains(self, key: PoolKey) -> Bool:
        if not self.pages.contains(key._block):
            return False
        ref page = self.pages._slots[key._block._slot].value.value()
        return (
            1 <= key._count <= Self.slots
            and 0 <= key._start <= Self.slots - key._count
            and 0 < key._ticket <= self.serial
            and page.starts[key._start]
            == ((UInt64(key._ticket) << 6) | UInt64(key._count - 1))
        )

    def check(self, key: PoolKey) raises PoolError:
        if not self.contains(key):
            raise PoolError.stale_or_foreign

    @staticmethod
    def _fit(free: UInt64) -> Int:
        comptime if Self.single:
            return Int(free != 0)
        else:
            return _longest_run(free)

    def _link(mut self, index: Int, fit: Int):
        """Push an unlinked block on the list for its fit."""
        var after = self.heads[fit] if fit else -1
        ref page = self.pages._slots[index].value.value()
        page.fit = fit
        page.prev = -1
        page.next = after
        if fit:
            self.heads[fit] = index
            self.ready |= UInt64(1) << UInt64(fit - 1)
            if after >= 0:
                self.pages._slots[after].value.value().prev = index

    def _refit(mut self, index: Int):
        """Move a block to the right list after its free slots changed."""
        ref page = self.pages._slots[index].value.value()
        var fit = Self._fit(page.free)
        var old = page.fit
        if fit == old:
            return
        if old:
            var prev = page.prev
            var next = page.next
            if next >= 0:
                self.pages._slots[next].value.value().prev = prev
            if prev >= 0:
                self.pages._slots[prev].value.value().next = next
            else:
                self.heads[old] = next
                if next < 0:
                    self.ready &= ~(UInt64(1) << UInt64(old - 1))
        self._link(index, fit)

    def _grow(mut self) raises PoolError -> Int:
        if len(self.pages) >= Int.max // Self.slots:
            raise PoolError.exhausted
        try:
            self.pages._check_additional(1)
        except:
            raise PoolError.exhausted
        var fresh = _Block[Self.P](
            Self.P(),
            _mask(Self.slots),
            List[UInt64](length=Self.slots, fill=0),
            0,
            -1,
            -1,
        )
        var index = self.pages.insert(fresh^)._slot
        self._link(index, Self._fit(_mask(Self.slots)))
        return index

    def acquire(mut self, count: Int) raises PoolError -> PoolKey:
        if count <= 0 or count > Self.slots:
            raise PoolError.invalid_count
        # Positive tickets leave six low bits for run length minus one.
        if self.serial == (Int.max >> 6):
            raise PoolError.exhausted
        # Take the tightest fit, keeping longer runs for longer requests.
        var fits = self.ready & ~(_mask(count) >> 1)
        var index: Int
        if fits:
            index = self.heads[Int(count_trailing_zeros(fits)) + 1]
        else:
            index = self._grow()
        ref page = self.pages._slots[index].value.value()
        var start = Int(count_trailing_zeros(_runs(page.free, count)))
        self.serial += 1
        page.starts[start] = (UInt64(self.serial) << 6) | UInt64(count - 1)
        page.free &= ~(_mask(count) << UInt64(start))
        self._refit(index)
        self.occupied += count
        self.runs += 1
        return PoolKey(self.pages._key(index), start, count, self.serial)

    def relinquish(mut self, key: PoolKey):
        # Caller checked liveness and extracted any owned payload.
        var index = key._block._slot
        ref page = self.pages._slots[index].value.value()
        page.free |= _mask(key._count) << UInt64(key._start)
        page.starts[key._start] = 0
        self._refit(index)
        self.occupied -= key._count
        self.runs -= 1

    def release_empty(mut self) -> Int:
        # Rebuild the lists without changing any live slot.
        var released = 0
        self.heads = Array[Int, Self.slots + 1](fill=-1)
        self.ready = 0
        for i in range(self.pages.slot_count() - 1, -1, -1):
            if self.pages._slots[i].value:
                var available = self.pages._slots[i].value.value().free
                if available == _mask(Self.slots):
                    _ = self.pages._remove_at(i)
                    released += 1
                else:
                    self._link(i, Self._fit(available))
        return released


struct _Bytes[n: Int](_Storage):
    var bytes: List[UInt8]

    def __init__(out self):
        self.bytes = List[UInt8](length=Self.n, fill=0)


struct ChunkPool[bytes_per_slot: Int, block_slots: Int = 64](Movable, Sized):
    """Owned blocks of fixed-size byte slots, including contiguous runs.

    A block holds 1...64 slots. Byte views borrow one live run. End the
    borrow before changing or moving the pool. Release invalidates all
    copies of the key. Retain one descriptor per peak block plus byte
    storage and one ticket per currently allocated slot.
    """

    comptime _Data = _Bytes[Self.bytes_per_slot * Self.block_slots]
    var _pool: _Blocks[Self._Data, Self.block_slots]

    def __init__(out self):
        """Create an empty pool in O(1) with a positive representable block size.
        """
        comptime assert (
            1 <= Self.block_slots <= 64
        ), "block must contain 1 to 64 slots"
        comptime assert (
            0 < Self.bytes_per_slot <= Int.max // Self.block_slots
        ), "invalid slot byte count"
        self._pool = _Blocks[Self._Data, Self.block_slots]()

    def __len__(self) -> Int:
        """Count occupied slots, including all members of each run, in O(1)."""
        return self._pool.occupied

    def allocations(self) -> Int:
        """Return the number of live runs in O(1)."""
        return self._pool.runs

    def block_count(self) -> Int:
        """Return the number of resident blocks in O(1)."""
        return len(self._pool.pages)

    def capacity(self) -> Int:
        """Count resident slots in O(1). Free slots may be fragmented."""
        return self.block_count() * Self.block_slots

    def contains(self, key: PoolKey) -> Bool:
        """Check owner and current run identity in O(1)."""
        return self._pool.contains(key)

    def acquire(mut self, count: Int = 1) raises PoolError -> PoolKey:
        """Reserve 1...block_slots adjacent slots and zero their bytes.

        Find a block in O(1) for any count, preferring the one whose
        longest free run is the tightest fit. Grow only if none fits.
        Clear O(count*bytes_per_slot) bytes. Growth initializes a block
        and appends its descriptor in amortized O(1) additional work.
        """
        var key = self._pool.acquire(count)
        var offset = key._start * Self.bytes_per_slot
        ref data = (
            self._pool.pages._slots[key._block._slot]
            .value.value()
            .storage.bytes
        )
        for i in range(offset, offset + Self.bytes_per_slot * count):
            data[i] = 0
        return key^

    def view(
        ref self, key: PoolKey
    ) raises PoolError -> Span[
        UInt8,
        origin_of(self._pool.pages._slots[0].value.value().storage.bytes[0]),
    ]:
        """Borrow the entire live run in O(1), writable on a mutable pool."""
        self._pool.check(key)
        ref data = (
            self._pool.pages._slots[key._block._slot]
            .value.value()
            .storage.bytes
        )
        var offset = key._start * Self.bytes_per_slot
        return Span(data)[offset : offset + Self.bytes_per_slot * key._count]

    def release(mut self, key: PoolKey) raises PoolError:
        """Invalidate a live run in O(1). Reject stale or foreign keys first."""
        self._pool.check(key)
        self._pool.relinquish(key)

    def release_empty(mut self) -> Int:
        """Discard all unoccupied blocks, returning their count.

        Scan peak descriptors once with constant scratch. Live keys survive.
        """
        return self._pool.release_empty()


struct _Objects[T: Movable & Deinitable, n: Int](_Storage):
    var values: List[Optional[Self.T]]

    def __init__(out self):
        comptime assert (
            size_of[Optional[Self.T]]() <= Int.max // Self.n
        ), "object block is too large"
        self.values = List[Optional[Self.T]](capacity=Self.n)
        for _ in range(Self.n):
            self.values.append(None)


struct ObjectPool[T: Movable & Deinitable, block_slots: Int = 64](
    Movable, Sized
):
    """Independent blocks for arbitrary movable objects.

    Store at most 64 values per block. Resident blocks own their
    payloads until removal, destruction or owner teardown. Growth
    moves descriptors, leaving existing objects in their own blocks.
    End all borrows before structural edits or moving the owner.
    """

    comptime _Data = _Objects[Self.T, Self.block_slots]
    var _pool: _Blocks[Self._Data, Self.block_slots, single=True]

    def __init__(out self):
        """Start empty in O(1), with 1...64 slots per block."""
        self._pool = _Blocks[Self._Data, Self.block_slots, single=True]()

    def __len__(self) -> Int:
        """Return the live object count in O(1)."""
        return self._pool.occupied

    def block_count(self) -> Int:
        """Return the number of resident blocks in O(1)."""
        return len(self._pool.pages)

    def capacity(self) -> Int:
        """Count resident slots in O(1)."""
        return self.block_count() * Self.block_slots

    def contains(self, key: PoolKey) -> Bool:
        """Return whether the key denotes a live object here, in O(1)."""
        return self._pool.contains(key)

    def insert(mut self, var value: Self.T) raises PoolError -> PoolKey:
        """Consume the argument, returning a fresh identity on success.

        Reuse takes O(1) plus the move. Growth also initializes a block
        and appends its descriptor in amortized O(1) additional work.
        """
        var key = self._pool.acquire(1)
        ref values = (
            self._pool.pages._slots[key._block._slot]
            .value.value()
            .storage.values
        )
        values[key._start] = Optional[Self.T](value^)
        return key^

    def __getitem__(
        ref self, key: PoolKey
    ) raises PoolError -> ref[
        self._pool.pages._slots[0].value.value().storage.values[0].value()
    ] Self.T:
        """Borrow a live value in O(1). A mutable pool permits mutation."""
        self._pool.check(key)
        ref values = (
            self._pool.pages._slots[key._block._slot]
            .value.value()
            .storage.values
        )
        return values[key._start].value()

    def remove(mut self, key: PoolKey) raises PoolError -> Self.T:
        """Move a value out and invalidate its key in O(1) plus the move."""
        self._pool.check(key)
        ref values = (
            self._pool.pages._slots[key._block._slot]
            .value.value()
            .storage.values
        )
        var result = values[key._start].take()
        self._pool.relinquish(key)
        return result^

    def destroy(mut self, key: PoolKey) raises PoolError:
        """Release one object in O(1) plus its destruction cost."""
        self._pool.check(key)
        ref values = (
            self._pool.pages._slots[key._block._slot]
            .value.value()
            .storage.values
        )
        values[key._start] = None
        self._pool.relinquish(key)

    def release_empty(mut self) -> Int:
        """Free empty blocks and return their count. All live keys survive.

        Scan peak descriptors once, plus one pass over released slots.
        """
        return self._pool.release_empty()
