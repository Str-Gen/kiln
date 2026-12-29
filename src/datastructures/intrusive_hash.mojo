"""Unique chained hash indices over caller-owned slots. See docs/intrusive-hash.md."""

from std.collections import Array, MutSpan
from std.sys import size_of

from .hash_map import _default_hash
from .intrusive import HookError, _check_hook, _END, _FREE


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
](Movable):
    """Borrow a fixed mutable record span for H independent unique indices.

    Keep record positions and keys stable. Equal keys must have equal
    hashes. Use pure hashing and equality. Invalid slot indices raise
    HookError.invalid_index. Operations affect hook zero by default.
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
