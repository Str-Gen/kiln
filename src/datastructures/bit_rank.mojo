"""Constant-time prefix counts over an immutable dense bitset."""

from std.bit import pop_count
from .dynamic_bitset import DynamicBitSet


struct BitRank(Copyable, Movable, Sized):
    """Own a bitset and set counts at eight-word boundaries and the end.

    No storage escapes. Copies own both buffers. Construction and copying
    take O(1+words) time and space. See docs/blue1/bit_rank.md.
    """

    comptime _STRIDE = 8
    var _bits: DynamicBitSet
    var _samples: List[Int]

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
