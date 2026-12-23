"""Faure quasi-random points over a prime base."""


def _faure_prime(dimension: Int) -> Int:
    var candidate = max(2, dimension)
    while True:
        var divisor = 2
        while divisor <= candidate // divisor and candidate % divisor != 0:
            divisor += 1
        if divisor > candidate // divisor:
            return candidate
        candidate += 1


def _faure_digits(base: UInt64) -> Int:
    var value = UInt64.max
    var result = 0
    while value != 0:
        result += 1
        value //= base
    return result


struct FaureSequence[dimension: Int](Copyable, Movable):
    """Prime-base Faure unit-cube points, beginning with the all-zero point.

    Index is a UInt64 and point snapshots are owned. Each successive
    coordinate applies the Pascal transform modulo the prime base.
    """

    comptime base = UInt64(_faure_prime(Self.dimension))
    comptime _digits = _faure_digits(Self.base)
    var _coeff: Array[Array[UInt64, Self._digits], Self._digits]
    var _index: UInt64
    var _exhausted: Bool

    def __init__(out self):
        """Build Pascal coefficients in O(Lmax^2) time/space."""
        comptime assert 1 <= Self.dimension <= 65521
        self._coeff = Array[Array[UInt64, Self._digits], Self._digits](
            fill=Array[UInt64, Self._digits](fill=0)
        )
        for j in range(Self._digits):
            self._coeff[0][j] = 1
            self._coeff[j][j] = 1
            for i in range(1, j):
                self._coeff[i][j] = (
                    self._coeff[i - 1][j - 1] + self._coeff[i][j - 1]
                ) % Self.base
        self._index = 0
        self._exhausted = False

    def seek(mut self, index: UInt64):
        """Set next point index in O(1), including zero and UInt64.max."""
        self._index = index
        self._exhausted = False

    def next_point(mut self) raises -> Array[Float64, Self.dimension]:
        """Return next point; O(d*L^2) time, O(Lmax+d) scratch.

        Fail unchanged once the last representable index was emitted.
        Floating coordinates are rounded and clamped below one.
        """
        if self._exhausted:
            raise Error("Faure sequence exhausted")
        var digits = Array[UInt64, Self._digits](fill=0)
        var n = self._index
        var length = 1
        digits[0] = n % Self.base
        n //= Self.base
        while n != 0:
            digits[length] = n % Self.base
            length += 1
            n //= Self.base
        var result = Array[Float64, Self.dimension](fill=0)
        for d in range(Self.dimension):
            if d != 0:
                for i in range(length):
                    var total = UInt64(0)
                    for j in range(i, length):
                        total += digits[j] * self._coeff[i][j]
                    digits[i] = total % Self.base
            var value = Float64(0)
            for i in range(length - 1, -1, -1):
                value = (value + Float64(digits[i])) / Float64(Self.base)
            result[d] = min(value, 0.9999999999999999)
        if self._index == UInt64.max:
            self._exhausted = True
        else:
            self._index += 1
        return result^
