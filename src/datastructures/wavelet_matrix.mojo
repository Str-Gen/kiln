"""Static unsigned range frequencies and order statistics. See D70."""

from std.collections import ImmSpan
from std.sys import size_of
from .bit_rank import BitRank
from .dynamic_bitset import DynamicBitSet


struct WaveletMatrix[bits: Int = 64](Copyable, Movable, Sized):
    """Own one packed rank dictionary per bit, most significant first.

    Require 1..64 bits. Storage and independent copy cost
    O(bits*(1+ceil(n/64))) machine words. See docs/blue1/wavelet_matrix.md.
    """

    var _levels: List[BitRank[selectable=False]]
    var _size: Int

    def __init__(out self, values: List[UInt64]) raises:
        """Index live input positions without retaining the List."""
        self = Self(Span(values))

    def __init__(out self, values: ImmSpan[UInt64, _]) raises:
        """Borrow for O(bits*(n+1)) build time with O(n+1) scratch.

        Support empty input. Reject values outside the selected width
        and unrepresentable permutation buffers.
        """
        comptime assert (
            1 <= Self.bits <= 64
        ), "wavelet width must be 1 through 64"
        var n = len(values)
        if n > Int.max // size_of[UInt64]():
            raise Error("wavelet scratch too large")
        comptime if Self.bits < 64:
            for x in values:
                if x >> UInt64(Self.bits):
                    raise Error("wavelet value exceeds bit width")
        var levels = List[BitRank[selectable=False]](capacity=Self.bits)
        var current = List[UInt64](capacity=n)
        current.extend(values)
        var scratch = List[UInt64](length=n, fill=0)
        for shift in range(Self.bits - 1, -1, -1):
            var mask = UInt64(1) << UInt64(shift)
            var flags = DynamicBitSet(n)
            var zeros = n
            for i in range(n):
                if current[i] & mask:
                    flags.set(i)
                    zeros -= 1
            levels.append(BitRank[selectable=False](flags^))
            if shift:
                var a = 0
                var b = zeros
                for x in current:
                    if x & mask:
                        scratch[b] = x
                        b += 1
                    else:
                        scratch[a] = x
                        a += 1
                swap(current, scratch)
        self._size = n
        self._levels = levels^

    def __len__(self) -> Int:
        """Return the input length in O(1), zero when empty."""
        return self._size

    def _check(self, start: Int, end: Int) raises:
        if start < 0 or end < start or end > self._size:
            raise Error("invalid wavelet interval")

    def _counts(
        self, start: Int, end: Int, key: UInt64
    ) raises -> Tuple[Int, Int]:
        # Return the numbers strictly below and equal to key.
        comptime if Self.bits < 64:
            if key >> UInt64(Self.bits):
                return end - start, 0
        var l = start
        var r = end
        var less = 0
        var mask = UInt64(1) << UInt64(Self.bits - 1)
        for level in self._levels:
            if l == r:
                break
            var a = level.rank(l)
            var b = level.rank(r)
            if key & mask:
                less += (r - l) - (b - a)
                var zeros = level.count(False)
                l = zeros + a
                r = zeros + b
            else:
                l -= a
                r -= b
            mask >>= 1
        return less, r - l

    def count_less(self, start: Int, end: Int, upper: UInt64) raises -> Int:
        """Count values below upper in [start,end) in O(bits).

        Require 0 <= start <= end <= n. Empty gives zero. O(1) scratch.
        """
        self._check(start, end)
        return self._counts(start, end, upper)[0]

    def count_equal(self, start: Int, end: Int, key: UInt64) raises -> Int:
        """Count key in [start,end) in O(bits) and O(1) scratch.

        Require 0 <= start <= end <= n. Empty or absent gives zero.
        """
        self._check(start, end)
        return self._counts(start, end, key)[1]

    def count(
        self, start: Int, end: Int, low: UInt64, high: UInt64
    ) raises -> Int:
        """Count [low,high) values in [start,end) in O(bits) and O(1) scratch.

        Require 0 <= start <= end <= n and low <= high. Empty gives zero.
        """
        self._check(start, end)
        if high < low:
            raise Error("inverted wavelet value interval")
        return (
            self._counts(start, end, high)[0] - self._counts(start, end, low)[0]
        )

    def kth(self, start: Int, end: Int, k: Int) raises -> UInt64:
        """Return zero-based rank k of [start,end) in O(bits) with O(1) scratch.

        Require 0 <= start <= end <= n and 0 <= k < end-start.
        Duplicate positions count independently. Empty has no valid k.
        """
        self._check(start, end)
        if k < 0 or k >= end - start:
            raise Error("missing wavelet rank")
        var l = start
        var r = end
        var rank = k
        var answer = UInt64(0)
        var mask = UInt64(1) << UInt64(Self.bits - 1)
        for level in self._levels:
            var a = level.rank(l)
            var b = level.rank(r)
            var count = (r - l) - (b - a)
            if rank < count:
                l -= a
                r -= b
            else:
                rank -= count
                answer |= mask
                var zeros = level.count(False)
                l = zeros + a
                r = zeros + b
            mask >>= 1
        return answer
