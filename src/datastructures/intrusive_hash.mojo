"""Unique chained hash indices over caller-owned slots. See docs/intrusive-hash.md."""

from std.collections import Array, ImmSpan, MutSpan
from std.iter import Iterator, StopIteration
from std.sys import size_of

from .hash_map import _default_hash
from .intrusive import HookError, _check_hook, _END, _FREE, _position


@fieldwise_init
struct _Chain(ImplicitlyCopyable):
    var bucket: Int
    var prev: Int
    var following: Int


def _check_buckets(count: Int) raises HookError:
    if count <= 0 or count > Int.max // size_of[Int]():
        raise HookError.invalid_range


struct HashNode[
    K: Hashable & Equatable & Movable & Deinitable,
    V: Movable & Deinitable,
    hooks: Int = 1,
](Movable):
    """Own key and payload with independent hash hooks. Keep bound slots fixed.
    """

    var key: Self.K
    """Immutable for the duration of a binding, including through aliases."""

    var value: Self.V
    """Payload independent of key equality and hash."""

    var _links: Array[_Chain, Self.hooks]
    var _digest: UInt64

    def __init__(out self, var key: Self.K, var value: Self.V):
        """Move in a record and initialize H independent hooks in O(H)."""
        comptime assert Self.hooks > 0, "positive intrusive hook count required"
        self.key = key^
        self.value = value^
        self._links = {fill = _Chain(_FREE, _END, _END)}
        self._digest = 0

    def bound(self) -> Bool:
        """Test the binding shared by all hooks in O(1)."""
        return self._links[0].bucket != _FREE

    def linked[hook: Int = 0](self) -> Bool:
        """Test membership on the selected hook in O(1)."""
        _check_hook[hook, Self.hooks]()
        return self._links[hook].bucket >= 0


struct IntrusiveHash[
    K: Hashable & Equatable & Movable & Deinitable,
    V: Movable & Deinitable,
    hooks: Int,
    o: MutOrigin,
    hash_key: def(K) thin -> UInt64 = _default_hash[K],
    grow: Bool = True,
](Movable):
    """Borrow a fixed mutable record span for H independent unique indices.

    Keep record positions and keys stable. Equal keys must have equal
    hashes. Use pure hashing and equality. Invalid slot indices raise
    HookError.invalid_index. Operations affect hook zero by default.

    Each hook doubles its buckets when its members would outnumber them.
    Set grow to False to leave every bucket count to rehash.
    """

    var _nodes: MutSpan[HashNode[Self.K, Self.V, Self.hooks], Self.o]
    var _heads: Array[List[Int], Self.hooks]
    var _sizes: Array[Int, Self.hooks]

    def __init__(
        out self,
        records: MutSpan[HashNode[Self.K, Self.V, Self.hooks], Self.o],
        *,
        buckets: Int = 8,
    ) raises HookError:
        """Bind N slots in O(H(N + buckets)) time and O(H * buckets) space.

        Accept empty spans. Reject invalid bucket counts with invalid_range
        and conflicting bindings with already_bound before changing any
        hook. Release every hook in O(H(N + 1)) time when dropped.
        """
        comptime assert Self.hooks > 0, "positive intrusive hook count required"
        _check_buckets(buckets)
        for i in range(len(records)):
            if records[i].bound():
                raise HookError.already_bound
        self._nodes = records
        self._heads = {
            fill_with = lambda h: List[Int](length=buckets, fill=_END)
        }
        self._sizes = {fill = 0}
        for i in range(len(records)):
            comptime for h in range(Self.hooks):
                self._nodes[i]._links[h].bucket = _END

    def __init__(out self, *, deinit move: Self):
        """Transfer all claims and bucket arrays in O(H) time."""
        self._nodes = move._nodes
        self._heads = move._heads^
        self._sizes = move._sizes^

    def __deinit__(deinit self):
        for i in range(len(self._nodes)):
            comptime for h in range(Self.hooks):
                self._nodes[i]._links[h] = _Chain(_FREE, _END, _END)

    def capacity(self) -> Int:
        """Return the number of record slots in O(1)."""
        return len(self._nodes)

    def size[hook: Int = 0](self) -> Int:
        """Return the linked count on one hook in O(1), initially zero."""
        _check_hook[hook, Self.hooks]()
        return self._sizes[hook]

    def bucket_count[hook: Int = 0](self) -> Int:
        """Return the positive number of bucket heads in O(1)."""
        _check_hook[hook, Self.hooks]()
        return len(self._heads[hook])

    def _index(self, i: Int) raises HookError:
        if i < 0 or i >= len(self._nodes):
            raise HookError.invalid_index

    def linked[hook: Int = 0](self, i: Int) raises HookError -> Bool:
        """Test membership of slot i on a particular hook in O(1)."""
        self._index(i)
        return self._nodes[i].linked[hook]()

    def key(self, i: Int) raises HookError -> ref[ImmOrigin(Self.o)] Self.K:
        """Borrow a read-only key in O(1), including detached slots."""
        self._index(i)
        return self._nodes[i].key

    def value(self, i: Int) raises HookError -> ref[Self.o] Self.V:
        """Borrow a payload in O(1), including detached slots."""
        self._index(i)
        return self._nodes[i].value

    def _bucket[hook: Int](self, digest: UInt64) -> Int __accesses(none Self.o):
        return Int(digest % UInt64(len(self._heads[hook])))

    def _find[
        hook: Int
    ](self, key: Self.K, digest: UInt64, bucket: Int) -> Int __accesses(
        imm Self.o
    ):
        var i = self._heads[hook][bucket]
        while i != _END:
            if self._nodes[i]._digest == digest and self._nodes[i].key == key:
                return i
            i = self._nodes[i]._links[hook].following
        return _END

    def _prepend[hook: Int](mut self, i: Int, bucket: Int):
        var head = self._heads[hook][bucket]
        self._nodes[i]._links[hook] = _Chain(bucket, _END, head)
        if head != _END:
            self._nodes[head]._links[hook].prev = i
        self._heads[hook][bucket] = i

    def insert[hook: Int = 0](mut self, i: Int) raises HookError -> Bool:
        """Link slot i unless an equal key is present.

        A linked slot raises already_linked. A different slot with the
        same key stays detached and returns False. An empty index accepts
        any valid slot. For constant-cost keys and n members, use one
        hash and expected amortized O(1) work under uniform hashing,
        O(1 + n) worst case. Growth reuses cached hashes, keeps slots and
        records in place and invalidates bucket numbers. With grow=False
        the expected work is O(1 + n/b) for b buckets, in O(1) space.
        Other hooks remain unchanged.
        """
        if self.linked[hook](i):
            raise HookError.already_linked
        var digest = Self.hash_key(self._nodes[i].key)
        var bucket = self._bucket[hook](digest)
        if self._find[hook](self._nodes[i].key, digest, bucket) != _END:
            return False
        # The key and hash policy are identical for all memberships.
        self._nodes[i]._digest = digest
        comptime if Self.grow:
            var buckets = self.bucket_count[hook]()
            if self._sizes[hook] >= buckets:
                # A caller may have shrunk far below the member count.
                self.rehash[hook](max(2 * buckets, self._sizes[hook] + 1))
                bucket = self._bucket[hook](digest)
        self._prepend[hook](i, bucket)
        self._sizes[hook] += 1
        return True

    def unlink[hook: Int = 0](mut self, i: Int) raises HookError:
        """Detach this membership in O(1) time and space without hashing.

        A detached slot raises wrong_owner, including in an empty index.
        Keep the record bound and leave all other hooks alone.
        """
        if not self.linked[hook](i):
            raise HookError.wrong_owner
        var link = self._nodes[i]._links[hook]
        if link.prev == _END:
            self._heads[hook][link.bucket] = link.following
        else:
            self._nodes[link.prev]._links[hook].following = link.following
        if link.following != _END:
            self._nodes[link.following]._links[hook].prev = link.prev
        self._nodes[i]._links[hook] = _Chain(_END, _END, _END)
        self._sizes[hook] -= 1

    def delete[hook: Int = 0](mut self, i: Int) raises HookError:
        """Detach a linked slot. Textbook name for unlink."""
        self.unlink[hook](i)

    def clear[hook: Int = 0](mut self):
        """Detach all members of one index without touching other hooks.

        O(b + n) time for b buckets and n members. O(1) space. No record
        moves or key operations. Empty is a no-op.
        """
        _check_hook[hook, Self.hooks]()
        if not self._sizes[hook]:
            return
        for bucket in range(self.bucket_count[hook]()):
            var i = self._heads[hook][bucket]
            while i != _END:
                var following = self._nodes[i]._links[hook].following
                self._nodes[i]._links[hook] = _Chain(_END, _END, _END)
                i = following
            self._heads[hook][bucket] = _END
        self._sizes[hook] = 0

    def bucket[hook: Int = 0](self, key: Self.K) -> Int __accesses(none Self.o):
        """Return the bucket for a borrowed key even on a miss or empty index.

        O(1) time plus one hash, O(1) scratch. No key retained.
        """
        _check_hook[hook, Self.hooks]()
        return self._bucket[hook](Self.hash_key(key))

    def find[
        hook: Int = 0
    ](self, key: Self.K) -> Optional[Int] __accesses(imm Self.o):
        """Return a slot or None on a miss, including on an empty index.

        Borrow the key for one hash. With constant-time keys, uniform
        hashing and n members in b buckets, use expected O(1 + n/b)
        work, O(1 + n) worst case and O(1) scratch. Growth keeps n <= b,
        so this is expected O(1) unless a caller shrinks the table.
        """
        _check_hook[hook, Self.hooks]()
        var digest = Self.hash_key(key)
        var group = self._bucket[hook](digest)
        return _position(self._find[hook](key, digest, group))

    def search[
        hook: Int = 0
    ](self, key: Self.K) -> Optional[Int] __accesses(imm Self.o):
        """Return a slot or None on a miss. Textbook name for find."""
        return self.find[hook](key)

    def bucket_slots[
        hook: Int = 0
    ](self, j: Int) raises HookError -> _Bucket[
        Self.K,
        Self.V,
        Self.hooks,
        hook,
        ImmOrigin(Self.o),
        origin_of(self)._get_owned_interior["chains"],
    ]:
        """Borrow slots from the head in O(1). Empty chains yield nothing.

        Reject out-of-range buckets with invalid_index. Finish using the
        iterator and its copies before a table edit. O(1) per step and
        O(1) scratch. Rebuilding can change the order.
        """
        if j < 0 or j >= self.bucket_count[hook]():
            raise HookError.invalid_index
        return {self._nodes.as_imm(), self._heads[hook][j]}

    def bucket_size[hook: Int = 0](self, j: Int) raises HookError -> Int:
        """Count a bucket in O(1 + members) time and O(1) space.

        Return zero for empty. Invalid bucket numbers raise invalid_index.
        """
        var count = 0
        for _ in self.bucket_slots[hook](j):
            count += 1
        return count

    def rehash[hook: Int = 0](mut self, buckets: Int) raises HookError:
        """Set the exact bucket count, including on an empty index.

        A count below the size lasts until the next insertion of a new
        key, or for good with grow=False.

        Reject unrepresentable or nonpositive counts with invalid_range.
        Equal counts are a no-op. Other hooks and slot identities stay
        fixed. Invalidate iterators. Use O(old + buckets + members) time,
        O(buckets) new storage and no hash or equality calls.
        """
        _check_buckets(buckets)
        if buckets == self.bucket_count[hook]():
            return
        var old = List[Int](length=buckets, fill=_END)
        swap(old, self._heads[hook])
        for head in old:
            var i = head
            while i != _END:
                # The remaining old suffix and the rebuilt prefixes
                # partition this chain. Save the suffix before relinking.
                var following = self._nodes[i]._links[hook].following
                var group = self._bucket[hook](self._nodes[i]._digest)
                self._prepend[hook](i, group)
                i = following


@fieldwise_init
struct _Bucket[
    K: Hashable & Equatable & Movable & Deinitable,
    V: Movable & Deinitable,
    hooks: Int,
    hook: Int,
    o: ImmOrigin,
    # The chain topology belongs to the table even though records do not.
    chains: ImmOrigin,
](Copyable, Iterator, Movable):
    comptime Element = Int
    var _nodes: ImmSpan[HashNode[Self.K, Self.V, Self.hooks], Self.o]
    var _next: Int

    def __iter__(self) -> Self:
        return self.copy()

    def __next__(mut self) raises StopIteration -> Int:
        var i = self._next
        if i == _END:
            raise StopIteration()
        self._next = self._nodes[i]._links[Self.hook].following
        return i
