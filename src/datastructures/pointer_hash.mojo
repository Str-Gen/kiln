"""Unique owners over scalar or grouped hashing. See docs/pointer-hash.md."""

from std.memory import OwnedPointer
from .hash_map import HashMap, _default_hash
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
