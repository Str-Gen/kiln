"""Exact squared Euclidean ordering in units of 2^-2148."""

from std.collections import Array
from std.memory import bitcast

comptime _Wide = SIMD[DType.uint128, 1]


def _parts(x: Float64) -> Tuple[_Wide, Int]:
    # |x| / 2^-1074 = significand << shift, including subnormals.
    var bits = bitcast[DType.uint64](abs(x))
    var exponent = Int(bits >> 52)
    var fraction = bits & UInt64(0xFFFFFFFFFFFFF)
    if exponent == 0:
        return _Wide(fraction), 0
    return _Wide(fraction | UInt64(0x10000000000000)), exponent - 1


struct _Squared(Copyable, Movable):
    # Gaps need at most 2099 bits. Another 63 bits cover the dimension.
    var words: Array[UInt64, 67]
    # Only words in [begin, end) may be nonzero, even after cancellation.
    var begin: Int
    var end: Int

    def __init__(out self):
        self.words = Array[UInt64, 67](fill=0)
        self.begin = 67
        self.end = 0

    def _word(mut self, var i: Int, var value: UInt64, subtract: Bool):
        if value == 0:
            return
        self.begin = min(self.begin, i)
        while value != 0:
            var old = self.words[i]
            if subtract:
                self.words[i] = old - value
                value = UInt64(old < value)
            else:
                self.words[i] = old + value
                value = UInt64(self.words[i] < old)
            i += 1
        self.end = max(self.end, i)

    def _term(mut self, product: _Wide, shift: Int, subtract: Bool):
        # Split the shifted 106-bit product over at most three words.
        var i = shift // 64
        var offset = _Wide(shift % 64)
        self._word(i, UInt64(product << offset), subtract)
        var rest = product >> (_Wide(64) - offset)
        self._word(i + 1, UInt64(rest), subtract)
        self._word(i + 2, UInt64(rest >> 64), subtract)

    def add_gap(mut self, x: Float64, y: Float64):
        var a, i = _parts(x)
        var b, j = _parts(y)
        self._term(a * a, 2 * i, False)
        self._term(b * b, 2 * j, False)
        # a²+b² >= 2ab, so subtraction cannot underflow.
        self._term(a * b, i + j + 1, (x < 0) == (y < 0))

    def compare(self, other: Self) -> Int:
        for i in range(
            max(self.end, other.end) - 1, min(self.begin, other.begin) - 1, -1
        ):
            if self.words[i] != other.words[i]:
                return -1 if self.words[i] < other.words[i] else 1
        return 0
