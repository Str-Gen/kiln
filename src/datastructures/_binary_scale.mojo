"""Scale finite binary64 mantissas without forming an out-of-range power."""

from std.math import frexp, inf, ldexp


def _rescale(value: Float64, shift: Int) -> Float64:
    # Shifts come from a bounded number of floating-point exponents.
    # The pinned ldexp forms an explicit power of two, so keep its
    # exponent in [-1022,1023]. Round into subnormals only at the end.
    if value == 0:
        return value
    var parts = frexp(value)
    var e = Int(parts[1]) + shift
    if e > 1024:
        return -inf[.float64]() if value < 0 else inf[.float64]()
    if e == 1024:
        return ldexp(parts[0] * 2, Int32(1023))
    if e < -1074:
        return value * 0
    if e < -1022:
        return ldexp(ldexp(parts[0], Int32(e + 1022)), Int32(-1022))
    return ldexp(parts[0], Int32(e))


struct _Wide(ImplicitlyCopyable):
    """Finite value with an independent binary exponent for rare repairs."""

    var fraction: Float64
    var exponent: Int

    def __init__(out self, value: Float64, exponent: Int = 0):
        var f = frexp(value)
        self.fraction = f[0]
        self.exponent = exponent + Int(f[1])

    def value(self) -> Float64:
        return _rescale(self.fraction, self.exponent)

    def __mul__(self, other: Self) -> Self:
        return Self(
            self.fraction * other.fraction, self.exponent + other.exponent
        )

    def __truediv__(self, other: Self) -> Self:
        return Self(
            self.fraction / other.fraction, self.exponent - other.exponent
        )

    def __add__(self, other: Self) -> Self:
        if self.fraction == 0:
            return other
        if other.fraction == 0:
            return self
        var e = max(self.exponent, other.exponent)
        return Self(
            _rescale(self.fraction, self.exponent - e)
            + _rescale(other.fraction, other.exponent - e),
            e,
        )
