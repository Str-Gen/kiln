"""Owning linear probing with optional SIMD control bytes."""
from std.bit import count_trailing_zeros, prev_power_of_two
from std.collections import ImmSpan, MutSpan
from std.memory import pack_bits
from std.sys import Endian, prefetch, size_of


def _default_hash[K: Hashable](key: K) -> UInt64:
    return hash(key)


@fieldwise_init
struct HashEntry[K: Copyable & Deinitable, V: Movable & Deinitable](
    Copyable where conforms_to(V, Copyable), Movable
):
    """Own a key/value pair. Copying is available for copyable values."""

    var key: Self.K
    var value: Self.V

    def into_value(deinit self) -> Self.V:
        """Consume this entry, drop its key and move the value in O(1).

        Costs exclude user-defined moves and destruction.
        """
        return self.value^


comptime _Grouped[width: Int] = width > 1 and Endian.native() == Endian.little


struct _Slot[
    K: Copyable & Deinitable, V: Movable & Deinitable, grouped: Bool = False
](Copyable where conforms_to(V, Copyable), Movable):
    var entry: Optional[HashEntry[Self.K, Self.V]]
    # The grouped layout records the used state in a separate byte.
    var used: Array[Bool, Int(not Self.grouped)]

    def __init__(out self):
        self.entry = None
        self.used = Array[Bool, Int(not Self.grouped)](fill=False)


@fieldwise_init
struct _EntryCursor[
    K: Copyable & Deinitable,
    V: Movable & Deinitable,
    width: Int,
    o: ImmOrigin,
    c: ImmOrigin,
](Copyable, Movable):
    """Borrow the same map and advance independently on an O(1) copy."""

    comptime _grouped = _Grouped[Self.width]

    var _slots: ImmSpan[_Slot[Self.K, Self.V, Self._grouped], Self.o]
    # Keep the scalar cursor free of group state.
    var _controls: Array[ImmSpan[UInt8, Self.c], Int(Self._grouped)]
    var _pending: Array[UInt64, Int(Self._grouped)]
    var _at: Int
    var _left: Int

    def remaining(self) -> Int:
        """Return the number of unread entries in O(1)."""
        return self._left

    def read(
        mut self, destination: MutSpan[HashEntry[Self.K, Self.V], _]
    ) -> Int where conforms_to(Self.V, Copyable):
        """Replace the fitting prefix with copies in snapshot order.

        Return the count, zero on empty input or output. O(1+slots
        examined) plus element costs. No cursor storage allocation.
        """
        var count = min(self._left, len(destination))
        comptime if Self._grouped:
            # Bits from a partially consumed group survive short reads.
            # Only live tags have their high bit set. Process the bits in
            # address order, just like the scalar slot scan.
            var live = self._pending[0]
            for written in range(count):
                while live == 0:
                    # SAFETY: a live entry remains. The group starts
                    # inside the table and has width-1 initialized padding
                    # bytes available. For capacity < width the mirrored
                    # entries follow every real entry, so the exact count
                    # stops us before any of those bits can be used.
                    var group = (
                        self._controls[0]
                        .unsafe_ptr()
                        .unsafe_load[width=Self.width](self._at)
                    )
                    self._at += Self.width
                    live = UInt64(pack_bits(group.ge(0x80)))
                var index = (
                    self._at - Self.width + Int(count_trailing_zeros(live))
                )
                live &= live - 1
                destination[written] = self._slots[index].entry.value().copy()
            self._pending[0] = live
        else:
            var written = 0
            while written < count:
                ref slot = self._slots[self._at]
                self._at += 1
                if slot.entry:
                    destination[written] = slot.entry.value().copy()
                    written += 1
        self._left -= count
        return count


struct HashMap[
    K: Copyable & Deinitable & Hashable & Equatable,
    V: Movable & Deinitable,
    hash_key: def(K) thin -> UInt64 = _default_hash[K],
    probe_width: Int = 1,
](Copyable where conforms_to(V, Copyable), Movable, Sized):
    """Own unique keys and values; equality must imply identical stable hashes.

    Move-only values support insertion, borrowing, key copies, merge,
    retention and removal. Copying the map or any of its values requires
    Copyable, including get, entries, entry_cursor and copying batches.

    Probe one slot by default. Width 8, 16, 32 or 64 enables SIMD
    fingerprint checks on little-endian targets, even in a short table.
    Each positive match is verified by key equality. See docs/hash-probing.md.

    Linear probing, live load <= 1/2, occupied load <= 3/4. Snapshot independence
    follows element copy semantics. A value borrow depends on the map's storage.
    Expected O(1) search/removal and amortized insertion under well-distributed
    hashing; probes are worst-case O(n+d+1), with n live and d deleted slots.
    Capacity scans cost O(C); rehash can cost O(C+n²) with adversarial hashes.
    All operation bounds exclude nonconstant element/hash/equality costs.
    """

    comptime _grouped = _Grouped[Self.probe_width]

    comptime _Storage = _Slot[Self.K, Self.V, Self._grouped]

    var _slots: List[Self._Storage]
    # Zero elements for scalar tables. A grouped table owns one byte list.
    var _controls: Array[List[UInt8], Int(Self._grouped)]
    var _size: Int
    var _occupied: Int

    def __init__(out self):
        """Construct a lazy empty map in O(1)."""
        comptime assert (
            Self.probe_width == 1
            or Self.probe_width == 8
            or Self.probe_width == 16
            or Self.probe_width == 32
            or Self.probe_width == 64
        ), "probe width must be 1, 8, 16, 32 or 64"
        self._slots = List[Self._Storage]()
        self._controls = Array[List[UInt8], Int(Self._grouped)](
            fill=List[UInt8]()
        )
        self._size = 0
        self._occupied = 0

    def __len__(self) -> Int:
        """Return the live entry count in O(1)."""
        return self._size

    def capacity(self) -> Int:
        """Return physical slot count in O(1), zero before first allocation."""
        return len(self._slots)

    def tombstones(self) -> Int:
        """Return deleted slot count in O(1); occupied = len + tombstones."""
        return self._occupied - self._size

    @staticmethod
    def _tag(digest: UInt64) -> UInt8:
        # Keep the original low bits for the home slot. Multiply modulo
        # 2^64 before taking seven upper bits so small identity hashes
        # also yield a spread of tags. 0 means never used, 1 means erased.
        return UInt8((digest * UInt64(0x9E3779B97F4A7C15)) >> 57) | 0x80

    @inline(.always)
    def _used(self, index: Int) -> Bool:
        comptime if Self._grouped:
            return self._controls[0][index] != 0
        else:
            return self._slots[index].used[0]

    @inline(.always)
    def _mark(mut self, index: Int, cap: Int, value: UInt8):
        comptime if Self._grouped:
            self._controls[0][index] = value
            if index < Self.probe_width - 1:
                self._controls[0][cap + index] = value

    def _probe_blocks[
        insert: Bool
    ](self, key: Self.K, digest: UInt64) -> Tuple[Bool, Int]:
        comptime width = Self.probe_width
        var cap = self.capacity()
        var start = Int(digest & UInt64(cap - 1))
        var tag = Self._tag(digest)
        var deleted = -1
        var controls = self._controls[0].unsafe_ptr()
        for _ in range(max(1, cap // width)):
            # SAFETY: start <= cap-1, with width-1 extra initialized bytes.
            # The suffix mirrors up to one whole table. In short tables
            # an empty slot is guaranteed within the first cap lanes, so
            # no later lane can be selected. Loads use byte alignment.
            var group = controls.unsafe_load[width=width](start)
            var empty = UInt64(pack_bits(group.eq(0)))
            # The low one-bit identifies the first empty slot. Unsigned
            # subtraction also gives an all-ones prefix when none is empty.
            var before = (empty & (UInt64(0) - empty)) - 1
            var candidates = UInt64(pack_bits(group.eq(tag))) & before
            while candidates != 0:
                var index = (start + Int(count_trailing_zeros(candidates))) & (
                    cap - 1
                )
                if self._slots[index].entry.value().key == key:
                    return True, index
                candidates &= candidates - 1
            comptime if insert:
                # A tombstone is only a provisional insertion position.
                # A matching live key later in the chain takes precedence.
                if deleted < 0 and self._occupied != self._size:
                    var holes = UInt64(pack_bits(group.eq(1))) & before
                    if holes != 0:
                        deleted = (start + Int(count_trailing_zeros(holes))) & (
                            cap - 1
                        )
            if empty != 0:
                comptime if insert:
                    if deleted < 0:
                        deleted = (start + Int(count_trailing_zeros(empty))) & (
                            cap - 1
                        )
                return False, deleted
            start = (start + width) & (cap - 1)
        return False, deleted

    def _probe(self, key: Self.K) -> Tuple[Bool, Int]:
        if not self.capacity():
            return False, -1
        return self._probe_hashed[False](key, Self.hash_key(key))

    def _probe_hashed[
        insert: Bool
    ](self, key: Self.K, digest: UInt64) -> Tuple[Bool, Int]:
        var cap = self.capacity()
        if cap == 0:
            return False, -1
        comptime if Self._grouped:
            if not __is_run_in_comptime_interpreter:
                return self._probe_blocks[insert](key, digest)
        var index = Int(digest & UInt64(cap - 1))
        var deleted = -1
        for _ in range(cap):
            if not self._used(index):
                return False, deleted if deleted >= 0 else index
            if self._slots[index].entry:
                if self._slots[index].entry.value().key == key:
                    return True, index
            else:
                comptime if insert:
                    if deleted < 0:
                        deleted = index
            index = (index + 1) & (cap - 1)
        # Bounded even if metadata is corrupt; valid tables always have empties.
        return False, deleted

    def contains(self, key: Self.K) -> Bool:
        """Borrow key; return membership (False if empty), without mutation.

        Expected O(1), worst O(n+d+1).
        """
        return self._probe(key)[0]

    def __contains__(self, key: Self.K) -> Bool:
        """Membership operator; same contract and bounds as contains."""
        return self.contains(key)

    def get(
        self, key: Self.K
    ) -> Optional[Self.V] where conforms_to(Self.V, Copyable):
        """Return an owned value copy, or None for a missing/empty lookup.

        Borrow key, no mutation; expected O(1), worst O(n+d+1), plus copying.
        """
        if not self.capacity():
            return None
        return self._get_hashed(key, Self.hash_key(key))

    def search(
        self, key: Self.K
    ) -> Optional[Self.V] where conforms_to(Self.V, Copyable):
        """Copy the mapped value, or None. Textbook name for get."""
        return self.get(key)

    def _prefetch_home(self, digest: UInt64):
        var cap = self.capacity()
        if cap:
            # SAFETY: cap is a nonzero power of two. This address is
            # within the live slot array and prefetch reads no payload.
            var index = Int(digest & UInt64(cap - 1))
            prefetch(
                self._slots.unsafe_ptr()
                .unsafe_offset(index)
                .unsafe_bitcast[UInt8]()
            )

    def _get_hashed(
        self, key: Self.K, digest: UInt64
    ) -> Optional[Self.V] where conforms_to(Self.V, Copyable):
        """Get a copy given the exact digest from this table's policy."""
        var found, index = self._probe_hashed[False](key, digest)
        if found:
            return Optional[Self.V](
                self._slots[index].entry.value().value.copy()
            )
        return None

    def borrow_value(
        ref self, key: Self.K
    ) raises -> ref[self._slots[0].entry.value().value] Self.V:
        """Borrow a mapped value; raise if the key is absent or the map is empty.

        A mutable map permits value mutation through the result. The key
        is only used for lookup. End the borrow before structurally mutating,
        moving, or destroying the map. Expected O(1), worst O(n+d+1).
        """
        var found, index = self._probe(key)
        if not found:
            raise Error("hash map key not found")
        return self._slots[index].entry.value().value

    @staticmethod
    def _slot_limit() -> Int:
        return Int(
            prev_power_of_two(
                UInt64(Int.max // max(1, size_of[Self._Storage]()))
            )
        )

    def _check_batch(self, count: Int) raises:
        # Even if all incoming keys are distinct, no growth request
        # can exceed this representable power of two at half load.
        comptime limit = Self._slot_limit()
        if count and (limit < 8 or count > limit // 2 - self._size):
            raise Error("hash container allocation is too large")

    @staticmethod
    def _checked_capacity(requested: Int) raises -> Int:
        if requested < 0:
            raise Error("negative hash container reserve")
        comptime MAX_SLOTS = Self._slot_limit()
        var cap = 8
        if cap > MAX_SLOTS:
            raise Error("hash container allocation is too large")
        while cap // 2 < requested:
            if cap > MAX_SLOTS // 2:
                raise Error("hash container allocation is too large")
            cap *= 2
        return cap

    def _rehash(mut self, cap: Int):
        self._rehash_prefix(cap, self.capacity())

    def _rehash_prefix(mut self, cap: Int, end: Int):
        # All live entries are before end. The old probe chains are
        # irrelevant because this pass reads only occupied optionals.
        var fresh: List[Self._Storage]
        comptime if conforms_to(Self.V, Copyable):
            fresh = {length = cap, fill = Self._Storage()}
        else:
            fresh = {length = cap, fill_with = lambda i: Self._Storage()}
        comptime if Self._grouped:
            var count = cap + Self.probe_width - 1 if cap else 0
            self._controls[0] = List[UInt8](length=count, fill=0)
        for i in range(end):
            if self._slots[i].entry:
                var entry = self._slots[i].entry.take()
                var digest = Self.hash_key(entry.key)
                var index = Int(digest & UInt64(cap - 1))
                comptime if Self._grouped:
                    while self._controls[0][index] != 0:
                        index = (index + 1) & (cap - 1)
                    self._mark(index, cap, Self._tag(digest))
                else:
                    while fresh[index].used[0]:
                        index = (index + 1) & (cap - 1)
                    fresh[index].used[0] = True
                fresh[index].entry = entry^
        self._slots = fresh^
        self._occupied = self._size

    def reserve(mut self, count: Int) raises:
        """Ensure room for count total live entries, not count extra entries.

        Negative/unrepresentable requests raise before mutation. Zero or a
        satisfied request is O(1), preserves tombstones, and never shrinks.
        Growth costs expected O(Cnew+Cold+n), worst O(Cnew+Cold+n²).
        Hashing and element moves must not raise; allocation follows List.
        """
        if count < 0:
            raise Error("negative hash container reserve")
        if count <= self.capacity() // 2:
            return
        self._rehash(Self._checked_capacity(count))

    def insert(mut self, var key: Self.K, var value: Self.V) raises -> Bool:
        """Consume key/value; return True if new, False if replacing.

        Equal-key replacement retains the ORIGINAL key, destroys the incoming
        key and old value, and owns the new value. New entries own both inputs.
        Expected amortized O(1); individual growth/cleanup is expected O(C),
        worst O(C+n²). Without rehash, worst O(n+d+1). No stable addresses/order.
        Capacity errors precede table mutation (owned arguments are consumed).
        """
        return self._insert[True](key^, value^)

    def insert_range(
        mut self, rows: ImmSpan[HashEntry[Self.K, Self.V], _]
    ) raises -> Int where conforms_to(Self.V, Copyable):
        """Copy only absent pairs in order and return the new-key count.

        Preserve the first representative and value on every hit.
        Empty input is a no-op. Check the all-distinct capacity bound
        before mutation. End value borrows first. Expected amortized
        O(1+len(rows)) with O(1) scratch except rehashes. See
        docs/hash-batches.md for worst cases and hash assumptions.
        """

        def keep(
            key: Self.K, mut current: Self.V, row: HashEntry[Self.K, Self.V]
        ):
            pass

        return self.insert_range(rows, on_duplicate=keep)

    def insert_or_assign_range(
        mut self, rows: ImmSpan[HashEntry[Self.K, Self.V], _]
    ) raises -> Int where conforms_to(Self.V, Copyable):
        """Insert in order, copying only the replacement value on hits.

        Preserve the first key and last value. Same return count,
        bounds, empty and capacity rules as insert_range.
        """

        def assign(
            key: Self.K, mut current: Self.V, row: HashEntry[Self.K, Self.V]
        ):
            current = row.value.copy()

        return self.insert_range(rows, on_duplicate=assign)

    def insert_range(
        mut self,
        rows: ImmSpan[HashEntry[Self.K, Self.V], _],
        *,
        on_duplicate: Some[def(Self.K, mut Self.V, HashEntry[Self.K, Self.V])],
    ) raises -> Int where conforms_to(Self.V, Copyable):
        """Insert missing pairs and combine every hit once in input order.

        Borrow the resident key, mutable value and incoming row for the
        call only. Do not reenter this map. Same costs and rules as
        keep-first insertion plus callback costs. Return new-key count.
        """
        self._check_batch(len(rows))
        var before = self._size
        for row in rows:
            var digest = Self.hash_key(row.key)
            var found, index = self._prepare(row.key, digest)
            if found:
                ref resident = self._slots[index].entry.value()
                on_duplicate(resident.key, resident.value, row)
            else:
                self._insert_at(index, digest, row.copy())
        return self._size - before

    def merge[
        source_hash: def(Self.K) thin -> UInt64, source_width: Int
    ](
        mut self, mut source: HashMap[Self.K, Self.V, source_hash, source_width]
    ) raises -> Int:
        """Move absent entries from a distinct map. Return the number moved.

        Preserve both entries on conflicts. Source capacity is unchanged.
        End all borrows first. Check worst-case growth before mutation.
        Empty source takes O(1). Otherwise add one scan of source capacity
        to insert_range bounds, with no row copies.
        """
        if not len(source):
            return 0
        self._check_batch(len(source))
        var before = self._size
        for i in range(source.capacity()):
            if source._slots[i].entry:
                _ = self._transfer_at(source, i)
        return self._size - before

    def _transfer_at[
        source_hash: def(Self.K) thin -> UInt64, source_width: Int
    ](
        mut self,
        mut source: HashMap[Self.K, Self.V, source_hash, source_width],
        i: Int,
    ) raises -> Bool:
        # The source slot is live. Probe with the destination policy
        # and finish all fallible work before detaching its entry.
        ref key = source._slots[i].entry.value().key
        var digest = Self.hash_key(key)
        var found, index = self._prepare(key, digest)
        if found:
            return False
        # Source survivors remain reachable through the tombstone.
        self._insert_at(index, digest, source._take_at(i))
        return True

    def setdefault(
        mut self, var key: Self.K, var default: Self.V
    ) raises -> ref[self._slots[0].entry.value().value] Self.V:
        """Insert only if absent, then borrow the mapped value mutably.

        Consume both arguments. On a hit preserve the existing key and
        value, discarding the arguments. Empty inserts the pair. End this
        borrow before another access to the map. Costs and errors as insert.
        """
        var _, index = self._place[False](key^, default^)
        return self._slots[index].entry.value().value

    def _insert[
        replace: Bool
    ](mut self, var key: Self.K, var value: Self.V) raises -> Bool:
        return self._place[replace](key^, value^)[0]

    def _place[
        replace: Bool
    ](mut self, var key: Self.K, var value: Self.V) raises -> Tuple[Bool, Int]:
        # A unique index can reject a conflict in this same probe, before
        # growth or replacement. Public insert retains assign-on-hit semantics.
        var digest = Self.hash_key(key)
        var found, index = self._prepare(key, digest)
        if found:
            comptime if replace:
                self._slots[index].entry.value().value = value^
        else:
            self._insert_at(
                index, digest, HashEntry[Self.K, Self.V](key^, value^)
            )
        return not found, index

    def _prepare(
        mut self, key: Self.K, digest: UInt64
    ) raises -> Tuple[Bool, Int]:
        # A miss returns a valid vacancy even if growth moved the slots.
        var found, index = self._probe_hashed[True](key, digest)
        if found:
            return True, index
        if self._size + 1 > self.capacity() // 2:
            self.reserve(self._size + 1)
            _, index = self._probe_hashed[True](key, digest)
        elif self._occupied + 1 > self.capacity() - self.capacity() // 4:
            self._rehash(self.capacity())
            _, index = self._probe_hashed[True](key, digest)
        return False, index

    def _insert_at(
        mut self,
        index: Int,
        digest: UInt64,
        var entry: HashEntry[Self.K, Self.V],
    ):
        # Use the vacancy from _prepare before any other structural edit.
        if not self._used(index):
            self._occupied += 1
        self._slots[index].entry = entry^
        comptime if Self._grouped:
            self._mark(index, self.capacity(), Self._tag(digest))
        else:
            self._slots[index].used[0] = True
        self._size += 1

    def _update_existing(mut self, key: Self.K, var value: Self.V):
        # The owner of a secondary index has already proved membership.
        var found, index = self._probe(key)
        debug_assert(found, "missing index entry")
        self._slots[index].entry.value().value = value^

    def _shrink_if_sparse(mut self):
        # Opt-in for owners requiring space linear in the live population.
        var cap = self.capacity()
        if cap > 8 and self._size <= cap // 8:
            self._rehash(cap // 2)

    def remove(mut self, key: Self.K) -> Bool:
        """Borrow key, destroy its entry if present, return whether removed.

        Missing/empty is False. Preserve a tombstone, never shrink or rehash.
        Expected O(1), worst O(n+d+1), plus element destruction.
        """
        var found, index = self._probe(key)
        if found:
            _ = self._take_at(index)
        return found

    def delete(mut self, key: Self.K) -> Bool:
        """Destroy an entry if present. Textbook name for remove."""
        return self.remove(key)

    def extract_entry(
        mut self, key: Self.K
    ) -> Optional[HashEntry[Self.K, Self.V]]:
        """Detach a stored key and value, returning None on an empty or missed lookup.

        Borrow key for this call. Preserve the stored representative,
        leave a tombstone on success and never rehash. End all prior
        borrows first. Expected O(1), worst O(n+d+1), plus move costs.
        """
        var found, index = self._probe(key)
        if not found:
            return None
        return self._take_at(index)

    def _take_at(mut self, index: Int) -> HashEntry[Self.K, Self.V]:
        # Caller holds an index from the last successful probe. An
        # occupied slot stays occupied after its entry has been moved out.
        var entry = self._slots[index].entry.take()
        comptime if Self._grouped:
            self._mark(index, self.capacity(), 1)
        self._size -= 1
        return entry^

    def retain(mut self, keep: Some[def(Self.K, Self.V) -> Bool]) -> Int:
        """Return the number removed and rebuild with no tombstones.

        Borrow each live pair once, in unspecified order. End prior borrows
        first. Never reenter the map from the predicate. Survivors move,
        empty releases storage. Expected O(C+1), worst O(C+k²+1) for
        k survivors. See docs/blue1/hash_retain.md.
        """
        var kept = 0
        for i in range(self.capacity()):
            if not self._slots[i].entry:
                continue
            ref row = self._slots[i].entry.value()
            if not keep(row.key, row.value):
                self._slots[i].entry = None
                continue
            # Only overwrite processed, vacant positions. No probe uses
            # the stale 'used' bits before the fresh table is installed.
            if kept != i:
                var entry = self._slots[i].entry.take()
                self._slots[kept].entry = entry^
            kept += 1
        var removed = self._size - kept
        self._size = kept
        # The old capacity already fits kept at half load. Doubling up
        # to it cannot overflow, so there is no fallible step after edits.
        var cap = 8 if kept else 0
        while cap // 2 < kept:
            cap *= 2
        self._rehash_prefix(cap, kept)
        return removed

    def clear(mut self):
        """Destroy all entries and tombstones, retain capacity; O(C+1).

        Previously returned copies/snapshots remain valid. Empty is allowed.
        """
        for i in range(self.capacity()):
            self._slots[i] = Self._Storage()
        comptime if Self._grouped:
            for i in range(len(self._controls[0])):
                self._controls[0][i] = 0
        self._size = 0
        self._occupied = 0

    comptime _Cursor[o: ImmOrigin, c: ImmOrigin] = _EntryCursor[
        Self.K, Self.V, Self.probe_width, o, c
    ]

    def entry_cursor(
        self,
    ) -> Self._Cursor[
        origin_of(self._slots[0]), origin_of(self._controls[0][0])
    ] where conforms_to(Self.V, Copyable):
        """Borrow for bounded reads in O(1), including empty tables.

        End all cursor uses before mutation, move or drop. Consume all
        n entries in O(capacity+calls) plus copy and replacement costs.
        """
        comptime Controls = ImmSpan[UInt8, origin_of(self._controls[0][0])]
        var controls = Controls()
        comptime if Self._grouped:
            controls = ImmSpan(self._controls[0])
        return Self._Cursor[
            origin_of(self._slots[0]), origin_of(self._controls[0][0])
        ](
            ImmSpan(self._slots),
            Array[Controls, Int(Self._grouped)](fill=controls),
            Array[UInt64, Int(Self._grouped)](fill=0),
            0,
            self._size,
        )

    def entries(
        self,
    ) -> List[HashEntry[Self.K, Self.V]] where conforms_to(Self.V, Copyable):
        """Return an independent owned snapshot in unspecified order.

        No mutation; empty yields an empty list. O(C+n) time, O(n) result slots,
        plus deep copy costs. Generated map copy costs O(C) plus payload copies.
        """
        var result = List[HashEntry[Self.K, Self.V]](capacity=self._size)
        for i in range(self.capacity()):
            if self._slots[i].entry:
                result.append(self._slots[i].entry.value().copy())
        return result^

    def keys(self) -> List[Self.K]:
        """Return independent owned keys; same snapshot contract as entries."""
        var result = List[Self.K](capacity=self._size)
        for i in range(self.capacity()):
            if self._slots[i].entry:
                result.append(self._slots[i].entry.value().key.copy())
        return result^
