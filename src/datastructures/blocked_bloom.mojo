"""One-word blocked Bloom filters for borrowed keys and packed batch queries."""

from std.collections import ImmSpan, Span
from .dynamic_bitset import (
    BitOrder,
    DynamicBitSet,
    _combine_words,
    _WordOperation,
)
from ._lane_mask import _lane_mask


trait BloomHash:
    """Map equivalent keys to a stable, deterministic UInt64 digest.

    Borrow each key without retaining or modifying it. A filter
    independently mixes the digest with its seed. Use the same key
    interpretation and hash state across all operations on a filter.
    """

    comptime Key: Copyable & Deinitable

    @staticmethod
    def digest(key: Self.Key) -> UInt64:
        """Return the digest for this key, without side effects."""
        ...


struct UInt64BloomHash(BloomHash):
    """Use the key as its own digest before seed mixing."""

    comptime Key = UInt64

    @staticmethod
    def digest(key: UInt64) -> UInt64:
        """Return key unchanged in O(1)."""
        return key


struct BloomHashOf[T: Copyable & Deinitable & Hashable](BloomHash):
    """Adapt a standard Hashable type for use in one hash domain."""

    comptime Key = Self.T

    @staticmethod
    def digest(key: Self.Key) -> UInt64:
        """Hash one borrowed value at the cost of the stdlib hash."""
        return hash(key)


def _validate[width: Int]():
    comptime assert width in (1, 2, 4, 8, 16), "invalid blocked Bloom width"


@inline(.always)
def _layout[
    width: Int, probes: Int
](
    digest: SIMD[.uint64, width],
    seed: UInt64,
    blocks: Int,
) -> Tuple[
    SIMD[.int, width], SIMD[.uint64, width]
]:
    comptime U = SIMD[.uint64, width]
    comptime W = SIMD[.uint128, width]
    var x = digest ^ seed
    var h: U
    var index: U
    comptime if width == 1:
        var p = x.cast[.uint128]() * W(0x9E3779B97F4A7C15)
        h = ((p >> 64).cast[.uint64]() ^ p.cast[.uint64]()) | 1
        index = ((h.cast[.uint128]() * W(Scalar[.uint128](blocks))) >> 64).cast[
            .uint64
        ]()
    else:
        # Use packed 32x32 -> 64 products. In base B = 2^32 each
        # partial sum fits: (B - 1)^2 + (B - 1) < B^2.
        var digit = U(0xFFFFFFFF)
        var a = x & digit
        var b = x >> 32
        var lo = a * U(0x7F4A7C15)
        var carry = b * U(0x7F4A7C15) + (lo >> 32)
        var middle = a * U(0x9E3779B9) + (carry & digit)
        var hi = b * U(0x9E3779B9) + (carry >> 32) + (middle >> 32)
        h = (hi ^ (lo & digit) ^ (middle << 32)) | 1
        # The upper half of h*blocks lies in [0,blocks). For
        # tables up to 2^32-1 words just two products suffice.
        if blocks <= 0xFFFFFFFF:
            var count = U(UInt64(blocks))
            index = ((h >> 32) * count + (((h & digit) * count) >> 32)) >> 32
        else:
            index = (
                (h.cast[.uint128]() * W(Scalar[.uint128](blocks))) >> 64
            ).cast[.uint64]()
    var pos = index.cast[.int]()
    var state = h * U(0xF1357AEA2E62A9C5)
    var mask = U(0)
    comptime for j in range(probes):
        mask |= U(1) << ((state >> U(UInt64(6 * (j + 1)))) & 63)
    return pos, mask


struct BlockedBloomFilter[Policy: BloomHash = UInt64BloomHash, probes: Int = 4](
    Copyable, Movable
):
    """Approximate membership with one UInt64 block per digest.

    Set 1 through 9 bits per key, allowing repeated positions.
    A negative answer certifies absence. Confirm positives when an
    exact answer matters. Never remove individual keys. Copying B
    words takes O(B) time and space. Keys are borrowed and never
    retained. SIMD widths count keys or words, not probe positions.
    """

    comptime Key = Self.Policy.Key
    var _bits: DynamicBitSet
    var _seed: UInt64

    def __init__(out self, bits: Int, seed: UInt64 = 0) raises:
        """Round a positive bit request up to a whole representable word.

        Reject nonpositive or overflowing sizes. Allocate and clear B
        words in O(B) time and space.
        """
        comptime assert (
            1 <= Self.probes <= 9
        ), "blocked Bloom probes must be 1 through 9"
        if bits <= 0 or bits > Int.max - 63:
            raise Error("invalid blocked Bloom size")
        self._bits = DynamicBitSet(((bits + 63) // 64) * 64)
        self._seed = seed

    def capacity(self) -> Int:
        """Return the actual bit budget in O(1)."""
        return len(self._bits)

    def occupied[width: Int = 1](self) -> Int:
        """Count set bits in O(B) work and O(width) scratch."""
        _validate[width]()
        return self._bits.count[width]()

    def blocks(self) -> List[UInt64]:
        """Copy the logical words in order in O(B) time and space."""
        return self._bits.to_blocks(BitOrder.lsb_first)

    def clear(mut self):
        """Remove all keys in O(B) time without reallocating."""
        self._bits.reset_all()

    def insert(mut self, key: Self.Key):
        """Set a key's bits idempotently. One hash plus O(probes) work."""
        var (i, mask) = _layout[1, Self.probes](
            Self.Policy.digest(key), self._seed, len(self._bits._words)
        )
        self._bits._words[i] |= mask

    def may_contain(self, key: Self.Key) -> Bool:
        """Test one key with one hash plus O(probes) work. Empty gives false."""
        var (i, mask) = _layout[1, Self.probes](
            Self.Policy.digest(key), self._seed, len(self._bits._words)
        )
        return (self._bits._words[i] & mask) == mask

    @inline(.always)
    def _group[
        width: Int
    ](self, keys: ImmSpan[Self.Key, _], i: Int) -> Tuple[
        SIMD[.int, width], SIMD[.uint64, width]
    ]:
        var digests = SIMD[.uint64, width](0)
        comptime for j in range(width):
            digests[j] = Self.Policy.digest(keys[i + j])
        return _layout[width, Self.probes](
            digests, self._seed, len(self._bits._words)
        )

    def insert_many[width: Int = 1](mut self, keys: ImmSpan[Self.Key, _]):
        """Insert n borrowed keys. Empty is a no-op.

        Use widths 1, 2, 4, 8 or 16. O(1+n*probes) plus n hashes
        and O(width) temporary storage. Repeated blocks are safe.
        """
        _validate[width]()
        var i = 0
        comptime if width > 1:
            while i <= len(keys) - width:
                var (ids, masks) = self._group[width](keys, i)
                # Several lanes can address the same word. Merge in
                # input order so every update sees the preceding bits.
                comptime for j in range(width):
                    self._bits._words[ids[j]] |= masks[j]
                i += width
        while i < len(keys):
            self.insert(keys[i])
            i += 1

    def may_contain_many[
        width: Int = 1
    ](self, keys: ImmSpan[Self.Key, _]) raises -> DynamicBitSet:
        """Return one candidate bit per input key, in order.

        Borrow n keys. Empty gives an empty set. Widths 1, 2, 4, 8
        or 16 use O(1+n*probes) work plus n hashes, O(width) scratch,
        and O(1+ceil(n/64)) independent result storage.
        """
        _validate[width]()
        var result = DynamicBitSet(len(keys))
        var i = 0
        comptime if width > 1:
            var words = self._bits._words.unsafe_ptr()
            while i <= len(keys) - width:
                var (ids, masks) = self._group[width](keys, i)
                # SAFETY: by the high-product bound each index is
                # strictly less than the number of allocated words.
                var data = words.unsafe_gather[width=width](ids)
                var hits = _lane_mask((data & masks).eq(masks))
                # Every supported width divides 64, so each group
                # is contained in a single result word.
                result._words[i // 64] |= hits << UInt64(i % 64)
                i += width
        while i < len(keys):
            if self.may_contain(keys[i]):
                result._words[i // 64] |= UInt64(1) << UInt64(i % 64)
            i += 1
        return result^

    def _combine[
        width: Int, union_bits: Bool
    ](self, other: Self) raises -> Self:
        _validate[width]()
        if self._seed != other._seed or self.capacity() != other.capacity():
            raise Error("incompatible blocked Bloom filters")
        var result = Self(self.capacity(), self._seed)
        comptime op = _WordOperation.OR if union_bits else _WordOperation.AND
        _combine_words[op, width](
            Span(self._bits._words),
            Span(other._bits._words),
            Span(result._bits._words),
        )
        return result^

    def merged[width: Int = 1](self, other: Self) raises -> Self:
        """Return the union filter. Require equal capacity and seed.

        Borrow both filters, allowing aliasing. O(B) work and output,
        O(width) temporary space. Empty is the union identity.
        """
        return self._combine[width, True](other)

    def intersected[width: Int = 1](self, other: Self) raises -> Self:
        """Return the wordwise intersection filter. Same costs as merged.

        Require equal capacity and seed. All shared keys still pass.
        False positives remain possible. Either empty gives empty.
        """
        return self._combine[width, False](other)
