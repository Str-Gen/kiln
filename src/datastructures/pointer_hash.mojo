"""Unique owners over scalar or grouped hashing. See docs/pointer-hash.md."""

from std.memory import OwnedPointer
from .hash_map import HashEntry, HashMap, _default_hash
from .pointer_container import PointerContainerError


struct PointerHashMap[
    K: Copyable & Deinitable & Hashable & Equatable,
    T: Deinitable,
    hash_key: def(K) thin -> UInt64 = _default_hash[K],
    probe_width: Int = 1,
](Movable, Sized):
    """Own one fixed-address payload per key, even for immovable types.

    Equal keys need equal stable hashes. End interior borrows before
    structural mutation, move or drop. Probe costs assume O(1) user
    operations. See HashMap for width, load and collision bounds.
    """

    var _owners: HashMap[
        Self.K, OwnedPointer[Self.T], Self.hash_key, Self.probe_width
    ]

    def __init__(out self):
        """Create an empty unallocated index in O(1)."""
        self._owners = {}

    def __init__(
        out self,
        var entries: HashMap[
            Self.K, OwnedPointer[Self.T], Self.hash_key, Self.probe_width
        ],
    ):
        """Adopt a matching table in O(1), retaining all payload addresses."""
        self._owners = entries^

    def __len__(self) -> Int:
        """Return the number of owners in O(1)."""
        return len(self._owners)

    def capacity(self) -> Int:
        """Return the physical slot count, initially zero, in O(1)."""
        return self._owners.capacity()

    def reserve(mut self, count: Int) raises:
        """Ensure space for count live owners with HashMap.reserve bounds.

        Reject negative or unrepresentable counts before changing state.
        Zero is a no-op. No payload moves on rehash.
        """
        self._owners.reserve(count)

    def __contains__(self, key: Self.K) -> Bool:
        """Test presence. False on empty, expected O(1), worst O(1 + capacity).
        """
        return key in self._owners

    def __getitem__(
        ref self, key: Self.K
    ) raises PointerContainerError -> ref[
        self._owners._slots[0].entry.value().value[]
    ] Self.T:
        """Borrow a payload. Raise missing_key on a miss, including empty.

        Borrow key for lookup. Expected O(1), worst O(1 + capacity).
        """
        var found, index = self._owners._probe(key)
        if not found:
            raise PointerContainerError.missing_key
        return self._owners._slots[index].entry.value().value[]

    def keys(self) -> List[Self.K]:
        """Copy keys in unspecified order. Empty on empty, O(1 + capacity)."""
        return self._owners.keys()

    def clear(mut self):
        """Drop all owners and retain capacity in O(1 + capacity)."""
        self._owners.clear()

    def try_insert(
        mut self, var key: Self.K, mut pending: Optional[OwnedPointer[Self.T]]
    ) raises -> Bool:
        """Consume the key and adopt a pending owner only on success.

        An empty optional or duplicate returns False. On False or a
        capacity error preserve the optional and all existing entries.
        Expected amortized O(1). See HashMap.insert for rehash bounds.
        """
        if not pending:
            return False
        var digest = Self.hash_key(key)
        var found, index = self._owners._prepare(key, digest)
        if found:
            return False
        # The vacancy is valid even after growth. No failure remains
        # between taking the incoming owner and installing the entry.
        self._owners._insert_at(index, digest, HashEntry(key^, pending.take()))
        return True

    def insert(
        mut self, var key: Self.K, var owner: OwnedPointer[Self.T]
    ) raises -> Optional[OwnedPointer[Self.T]]:
        """Return the incoming owner on a duplicate and None on insertion.

        Consume the key in either case. A capacity error consumes both
        arguments. Same costs as try_insert, including empty input.
        """
        var pending = Optional(owner^)
        _ = self.try_insert(key^, pending)
        return pending^

    def replace(
        mut self, key: Self.K, var owner: OwnedPointer[Self.T]
    ) raises PointerContainerError -> OwnedPointer[Self.T]:
        """Exchange a present owner without changing its key.

        A miss raises missing_key and consumes the argument, including
        in an empty map. Expected O(1), worst O(1 + capacity).
        """
        var found, index = self._owners._probe(key)
        if not found:
            raise PointerContainerError.missing_key
        swap(self._owners._slots[index].entry.value().value, owner)
        return owner^

    def extract_entry(
        mut self, key: Self.K
    ) -> Optional[HashEntry[Self.K, OwnedPointer[Self.T]]]:
        """Remove and return the resident key and owner, None on a miss.

        Borrow key for lookup. Empty input misses. Keep capacity.
        Expected O(1), worst O(1 + capacity). Never move a payload.
        """
        return self._owners.extract_entry(key)

    def extract(mut self, key: Self.K) -> Optional[OwnedPointer[Self.T]]:
        """Remove and return only the owner. Same rules as extract_entry."""
        var held = self.extract_entry(key)
        if not held:
            return None
        return held.take().into_value()

    def transfer[
        source_hash: def(Self.K) thin -> UInt64, source_width: Int
    ](
        mut self,
        mut source: PointerHashMap[Self.K, Self.T, source_hash, source_width],
        key: Self.K,
    ) raises -> Bool:
        """Move one resident pair from a distinct source if absent here.

        Return False on a source miss or conflict, including empty input.
        Capacity errors precede transfer. End borrows on both maps first.
        One source probe plus insertion costs. Expected amortized O(1).
        """
        var found, slot = source._owners._probe(key)
        if not found:
            return False
        return self._owners._transfer_at(source._owners, slot)

    def merge[
        source_hash: def(Self.K) thin -> UInt64, source_width: Int
    ](
        mut self,
        mut source: PointerHashMap[Self.K, Self.T, source_hash, source_width],
    ) raises -> Int:
        """Transfer all nonconflicting pairs and return the number moved.

        Preserve both owners on a conflict. End borrows first. The source
        must be distinct. Empty source takes O(1). Same all-distinct
        capacity check and source scan plus insertion bounds as HashMap.merge.
        """
        return self._owners.merge(source._owners)


trait PointerKey:
    """A stable projection for fixed-address objects."""

    comptime Element: Deinitable
    """The resident object, possibly immovable."""
    comptime Key: Copyable & Deinitable & Hashable & Equatable
    """The independent index key. Equal keys must have equal hashes."""

    @staticmethod
    def key(value: Self.Element) -> Self.Key:
        """Return an owned key, stable for the whole residency."""
        ...


struct PointerHashSet[
    Policy: PointerKey,
    hash_key: def(Policy.Key) thin -> UInt64 = _default_hash[Policy.Key],
    probe_width: Int = 1,
](Movable, Sized):
    """Own one fixed-address object per projected key.

    End borrows before structural edits, move or drop. Keep the
    projection stable even through interior mutability. All costs
    exclude user operations. See PointerHashMap for growth bounds.
    """

    comptime Key = Self.Policy.Key
    comptime Element = Self.Policy.Element
    var _index: PointerHashMap[
        Self.Key, Self.Element, Self.hash_key, Self.probe_width
    ]

    def __init__(out self):
        """Create an empty unallocated set in O(1)."""
        self._index = PointerHashMap[
            Self.Key, Self.Element, Self.hash_key, Self.probe_width
        ]()

    def __len__(self) -> Int:
        """Return the number of resident objects in O(1)."""
        return len(self._index)

    def capacity(self) -> Int:
        """Return the physical slot count in O(1), initially zero."""
        return self._index.capacity()

    def reserve(mut self, count: Int) raises:
        """Reserve for count live keys, preserving all object addresses.

        Zero does nothing. Reject invalid counts before mutation.
        Use PointerHashMap.reserve costs without reprojecting.
        """
        self._index.reserve(count)

    def __contains__(self, key: Self.Key) -> Bool:
        """Test presence. False on empty, expected O(1), worst O(1+capacity)."""
        return key in self._index

    def __getitem__(
        self, key: Self.Key
    ) raises PointerContainerError -> ref[self._index[key]] Self.Element:
        """Borrow read-only. Raise missing_key on a miss, including empty.

        Borrow key for lookup. Expected O(1), worst O(1+capacity).
        """
        return self._index[key]

    def keys(self) -> List[Self.Key]:
        """Copy keys in unspecified order. Empty on empty, O(1+capacity)."""
        return self._index.keys()

    def clear(mut self):
        """Destroy all residents and retain capacity in O(1+capacity)."""
        self._index.clear()

    def add(mut self, var owner: OwnedPointer[Self.Element]) raises -> Bool:
        """Consume an owner even on error. Keep the first object per key.

        Return True on insertion, False on duplicate. Project once.
        Expected amortized O(1), with PointerHashMap.insert bounds.
        """
        return not self.insert(owner^)

    def insert(
        mut self, var owner: OwnedPointer[Self.Element]
    ) raises -> Optional[OwnedPointer[Self.Element]]:
        """Return the unchanged incoming owner on duplicate, None on success.

        A capacity error consumes the argument. Same costs as add.
        """
        var key = Self.Policy.key(owner[])
        return self._index.insert(key^, owner^)

    def try_insert(
        mut self, mut pending: Optional[OwnedPointer[Self.Element]]
    ) raises -> Bool:
        """Take a pending owner only on insertion, returning True.

        Return False for empty input or duplicate. Preserve pending
        on False and on capacity error. Same costs as add.
        """
        if not pending:
            return False
        var key = Self.Policy.key(pending.value()[])
        return self._index.try_insert(key^, pending)

    def extract_entry(
        mut self, key: Self.Key
    ) -> Optional[HashEntry[Self.Key, OwnedPointer[Self.Element]]]:
        """Remove and return the cached key and owner without projecting.

        Borrow key. A miss, including empty input, gives None.
        Keep capacity. Expected O(1), worst O(1+capacity).
        """
        return self._index.extract_entry(key)

    def extract(
        mut self, key: Self.Key
    ) -> Optional[OwnedPointer[Self.Element]]:
        """Remove and return only the owner. Same rules as extract_entry."""
        return self._index.extract(key)

    def transfer[
        h: def(Self.Key) thin -> UInt64, w: Int
    ](
        mut self, mut source: PointerHashSet[Self.Policy, h, w], key: Self.Key
    ) raises -> Bool:
        """Transfer one cached entry between distinct sets without projecting.

        Return False on source miss or conflict. Capacity errors
        precede transfer. Use PointerHashMap.transfer bounds.
        """
        return self._index.transfer(source._index, key)

    def transfer[
        P: PointerKey, h: def(P.Key) thin -> UInt64, w: Int
    ](
        mut self, mut source: PointerHashSet[P, h, w], key: P.Key
    ) raises -> Bool where (P.Element == Self.Element and P != Self.Policy):
        """Move one owner from a distinct set, selecting by source key.

        A source miss or destination conflict returns False, including
        empty source. Capacity errors precede transfer. Reproject only
        when the policies differ. Expected amortized O(1), with one
        source lookup and destination insertion costs.
        """
        ref src = source._index._owners
        var present, slot = src._probe(key)
        if not present:
            return False
        var projected = Self.Policy.key(
            rebind[Self.Element](src._slots[slot].entry.value().value[])
        )
        var digest = Self.hash_key(projected)
        ref dst = self._index._owners
        var found, index = dst._prepare(projected, digest)
        if found:
            return False
        # The two indexes are distinct. Preparing the destination
        # cannot invalidate the source slot, and only moves remain.
        var owner = rebind_var[OwnedPointer[Self.Element]](
            src._take_at(slot).into_value()
        )
        dst._insert_at(index, digest, HashEntry(projected^, owner^))
        return True

    def merge[
        h: def(Self.Key) thin -> UInt64, w: Int
    ](mut self, mut source: PointerHashSet[Self.Policy, h, w]) raises -> Int:
        """Transfer all nonconflicting owners and count them.

        Require distinct sets and a common projection. Preserve both
        owners on conflicts. O(1) on empty source. Otherwise follow
        PointerHashMap.merge for capacity checks and insertion bounds.
        """
        return self._index.merge(source._index)
