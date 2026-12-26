"""Exact dyadics for bounded-degree root predicates and moment identities."""

from std.memory import bitcast
from ._exact_products import _Bins, _Factor, _magnitude


comptime _Wide = SIMD[DType.uint128, 1]
comptime _Signed = SIMD[DType.int128, 1]


struct _Dyadic(Copyable, Movable):
    """Sign times a little-endian magnitude times (2**64)**base.

    Zero has no words. Otherwise the first and last words are nonzero.
    Only used in a fixed number of products, sums and comparisons.
    """

    var sign: Int
    var base: Int
    var words: List[UInt64]

    def __init__(out self, value: Float64 = 0):
        self.sign = 0
        self.base = 0
        self.words = List[UInt64]()
        if value == 0:
            return
        var f = _Factor(value)
        # 1074 = 17 * 64 - 14. Divide a nonnegative bit offset.
        self.sign = f.sign
        self.base = (f.shift + 14) // 64 - 17
        var bits = _Wide(f.mantissa) << _Wide((f.shift + 14) % 64)
        if UInt64(bits):
            self.words.append(UInt64(bits))
        else:
            self.base += 1
        if bits >> 64:
            self.words.append(UInt64(bits >> 64))

    @staticmethod
    def from_products(mut bins: _Bins) -> Self:
        """Repack a signed sum in base 2**60 as a normalized dyadic."""
        var (negative, top) = _magnitude(bins)
        var result = Self()
        if not bins[top]:
            return result^
        result.sign = -1 if negative else 1
        # The unit of the first bin is 2**-2148 = 2**28 * (2**64)**-34.
        result.base = -34
        result.words = List[UInt64](capacity=top + 2)
        var chunk = _Wide(0)
        var used = 28
        for i in range(top + 1):
            chunk |= _Wide(bins[i]) << _Wide(used)
            used += 60
            if used >= 64:
                result.words.append(UInt64(chunk))
                chunk >>= 64
                used -= 64
        if chunk:
            result.words.append(UInt64(chunk))
        result._normalize()
        return result^

    def _normalize(mut self):
        while self.words and not self.words[len(self.words) - 1]:
            _ = self.words.pop()
        if not self.words:
            self.sign = 0
            self.base = 0
            return
        var skip = 0
        while not self.words[skip]:
            skip += 1
        if skip:
            self.base += skip
            for i in range(len(self.words) - skip):
                self.words[i] = self.words[i + skip]
            for _ in range(skip):
                _ = self.words.pop()

    def _word(self, i: Int) -> _Signed:
        if self.base <= i < self.base + len(self.words):
            return _Signed(self.words[i - self.base])
        return 0

    def plus(self, other: Self, direction: Int = 1) -> Self:
        """Add self and ±other. Signed carries propagate across word gaps."""
        if not self.sign:
            var result = other.copy()
            result.sign *= direction
            return result^
        if not other.sign:
            return self.copy()
        var result = Self()
        result.sign = self.sign
        result.base = min(self.base, other.base)
        var stop = max(
            self.base + len(self.words), other.base + len(other.words)
        )
        result.words = List[UInt64](capacity=stop - result.base + 1)
        var carry = _Signed(0)
        var op = _Signed(direction * self.sign * other.sign)
        for i in range(result.base, stop):
            carry += self._word(i) + op * other._word(i)
            result.words.append(UInt64(carry))
            carry >>= 64
        if carry < 0:
            result.sign = -result.sign
            var borrow = _Wide(1)
            for i in range(len(result.words)):
                borrow += _Wide(~result.words[i])
                result.words[i] = UInt64(borrow)
                borrow >>= 64
        elif carry:
            result.words.append(UInt64(carry))
        result._normalize()
        return result^

    def product(self, other: Self) -> Self:
        var result = Self()
        if not (self.sign and other.sign):
            return result^
        result.sign = self.sign * other.sign
        result.base = self.base + other.base
        result.words = List[UInt64](
            length=len(self.words) + len(other.words), fill=0
        )
        for i in range(len(self.words)):
            if not self.words[i]:
                continue
            var carry = _Wide(0)
            for j in range(len(other.words)):
                # (B-1)^2 + (B-1) + (B-1) = B^2 - 1 fits, B = 2^64.
                carry += _Wide(self.words[i]) * _Wide(other.words[j]) + _Wide(
                    result.words[i + j]
                )
                result.words[i + j] = UInt64(carry)
                carry >>= 64
            result.words[i + len(other.words)] = UInt64(carry)
        result._normalize()
        return result^

    def scaled(self, top: Int) -> Float64:
        """Approximate self times (2**64)**(-top) for a shared scale."""
        if not self.sign:
            return 0
        var n = len(self.words)
        var gap = top - (self.base + n - 1)
        if gap >= 16:
            # Magnitude below 2**-960. The sign filter covers this case
            # with its absolute error bound.
            return 0
        var scale = bitcast[.float64](UInt64(1023 - 64 * gap) << 52)
        var result = Float64(self.words[n - 1])
        if n > 1:
            var inv = bitcast[.float64](UInt64(1023 - 64) << 52)
            result += Float64(self.words[n - 2]) * inv
        return (-result if self.sign < 0 else result) * scale
