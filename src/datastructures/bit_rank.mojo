"""Constant-time prefix counts over an immutable dense bitset."""

from std.bit import pop_count, count_trailing_zeros
from .dynamic_bitset import DynamicBitSet


# Select directory geometry. Offsets count 512-bit blocks from the block
# of the first match of their group, so they fit 16 bits in a dense group.
comptime _GROUP = 4096
comptime _WIDE = 1 << 15
comptime _SUBGROUP = 256
comptime _LONG = 128
comptime _SUBGROUPS = _GROUP // _SUBGROUP


struct _SelectDirectory(Copyable, Movable):
    """Locate the block of any match of one bit value in O(1).

    Groups hold 4096 consecutive matches. A wide group spans at least
    2^15 blocks and lists every position. Any other group records the
    starts of its 256-match subgroups. A long subgroup spans at least
    128 blocks and lists the block of each match. Every other subgroup
    leaves at most 128 candidate blocks.
    """

    var _groups: List[Tuple[Int, Int]]
    """Base block and record start, or a complemented _wide index."""

    var _wide: List[Int]
    var _near: List[UInt16]
    """Per dense group: long mask, 16 subgroup ends, then long lists."""

    def __init__(out self):
        """Create the directory of an absent bit value."""
        self._groups = []
        self._wide = []
        self._near = []


struct BitRank[selectable: Bool = True](Copyable, Movable, Sized):
    """Own a bitset and set counts at eight-word boundaries and the end.

    No storage escapes. Copies own all buffers. Construction and copying
    take O(1+words) time and space. Set selectable to False to omit the
    select directories when only rank is needed. See
    docs/blue1/bit_rank.md.
    """

    comptime _STRIDE = 8
    var _bits: DynamicBitSet
    var _samples: List[Int]
    var _zeros: _SelectDirectory
    var _ones: _SelectDirectory

    def __init__(out self, var bits: DynamicBitSet):
        """Consume the given bitset, allowing the empty universe."""
        self._bits = bits^
        var words = len(self._bits._words)
        self._samples = List[Int](
            capacity=(words + Self._STRIDE - 1) // Self._STRIDE + 1
        )
        var total = 0
        for i in range(words):
            if i % Self._STRIDE == 0:
                self._samples.append(total)
            total += Int(pop_count(self._bits._words[i]))
        self._samples.append(total)
        self._zeros = _SelectDirectory()
        self._ones = _SelectDirectory()
        comptime if Self.selectable:
            self._zeros = self._directory(False)
            self._ones = self._directory(True)

    def _before(self, block: Int, value: Bool) -> Int:
        # Count matches before the start of an existing block.
        var ones = self._samples[block]
        return ones if value else block * (64 * Self._STRIDE) - ones

    def _advance(self, block: Int, k: Int, value: Bool) -> Int:
        # Walk from a block at or before match k to the block holding it.
        var b = block
        while b + 2 < len(self._samples) and self._before(b + 1, value) <= k:
            b += 1
        return b

    def _directory(self, value: Bool) -> _SelectDirectory:
        # Each cursor below only moves forward through its own group. A list
        # of m entries is written only for a span of at least 4m words, so
        # the whole pass takes O(words) time.
        var result = _SelectDirectory()
        var total = self.count(value)
        var block = 0
        for start in range(0, total, _GROUP):
            var end = min(start + _GROUP, total)
            var base = self._advance(block, start, value)
            block = self._advance(base, end - 1, value)
            if block - base >= _WIDE:
                result._groups.append((base, ~len(result._wide)))
                var b = base
                for k in range(start, end):
                    b = self._advance(b, k, value)
                    result._wide.append(self._within(b, k, value))
                continue
            var at = len(result._near)
            result._groups.append((base, at))
            result._near.append(0)
            var b = base
            for j in range(1, _SUBGROUPS + 1):
                b = self._advance(b, min(start + j * _SUBGROUP, end - 1), value)
                result._near.append(UInt16(b - base))
            var long = UInt16(0)
            var lo = 0
            for j in range(_SUBGROUPS):
                var hi = Int(result._near[at + 1 + j])
                if hi - lo >= _LONG:
                    long |= UInt16(1) << UInt16(j)
                    b = base + lo
                    var first = start + j * _SUBGROUP
                    for k in range(first, min(first + _SUBGROUP, end)):
                        b = self._advance(b, k, value)
                        result._near.append(UInt16(b - base))
                lo = hi
            result._near[at] = long
        return result^

    def __len__(self) -> Int:
        """Return the universe size in O(1)."""
        return len(self._bits)

    def test(self, index: Int) raises -> Bool:
        """Read one bit in O(1). Raise outside [0,len(self))."""
        return self._bits.test(index)

    def count(self, value: Bool = True) -> Int:
        """Return the number of matching bits in O(1). Empty gives zero."""
        var ones = self._samples[len(self._samples) - 1]
        return ones if value else len(self) - ones

    def rank(self, end: Int, value: Bool = True) raises -> Int:
        """Count value in [0,end) in O(1). Require 0 <= end <= len(self)."""
        if end < 0 or end > len(self):
            raise Error("rank endpoint outside bitset")
        var word = end // 64
        var block = word // Self._STRIDE
        var ones = self._samples[block]
        for j in range(block * Self._STRIDE, word):
            ones += Int(pop_count(self._bits._words[j]))
        var tail = end % 64
        if tail:
            var mask = (UInt64(1) << UInt64(tail)) - 1
            ones += Int(pop_count(self._bits._words[word] & mask))
        return ones if value else end - ones

    def select(self, k: Int, value: Bool = True) raises -> Int:
        """Return the position of match k (zero-based), or len(self) if absent.

        Negative k raises. O(1) worst case and O(1) scratch. Requires a
        selectable index. See docs/blue1/bit_select.md.
        """
        comptime assert Self.selectable, "BitRank was built without select"
        if k < 0:
            raise Error("negative bit ordinal")
        if k >= self.count(value):
            return len(self)
        ref directory = self._ones if value else self._zeros
        var (base, at) = directory._groups[k // _GROUP]
        var r = k % _GROUP
        if at < 0:
            return directory._wide[~at + r]
        ref near = directory._near
        var j = r // _SUBGROUP
        var long = near[at]
        if (long >> UInt16(j)) & 1:
            # Lists follow the record in subgroup order.
            var earlier = long & ((UInt16(1) << UInt16(j)) - 1)
            var list = at + 1 + _SUBGROUPS
            list += Int(pop_count(earlier)) * _SUBGROUP
            return self._within(
                base + Int(near[list + r % _SUBGROUP]), k, value
            )
        # The last block with at most k earlier matches holds match k. Fewer
        # than _LONG separates the ends, so at most seven halvings remain.
        var lo = base + (Int(near[at + j]) if j else 0)
        var hi = base + Int(near[at + 1 + j])
        while lo < hi:
            var mid = lo + (hi - lo + 1) // 2
            if self._before(mid, value) <= k:
                lo = mid
            else:
                hi = mid - 1
        return self._within(lo, k, value)

    def _within(self, block: Int, k: Int, value: Bool) -> Int:
        # Find match k inside its block, at most eight words.
        var remaining = k - self._before(block, value)
        var first = block * Self._STRIDE
        var words = len(self._bits._words)
        for i in range(first, min(words, first + Self._STRIDE)):
            var word = self._bits._words[i]
            if not value:
                word = ~word
                if i == words - 1 and len(self) % 64:
                    word &= (UInt64(1) << UInt64(len(self) % 64)) - 1
            var found = Int(pop_count(word))
            if remaining < found:
                # Remove earlier matches in this word, at most 63.
                for _ in range(remaining):
                    word &= word - 1
                return i * 64 + Int(count_trailing_zeros(word))
            remaining -= found
        debug_assert(False, "inconsistent bit rank directory")
        return len(self)
