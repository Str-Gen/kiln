"""Scale finite binary64 mantissas without forming an out-of-range power."""

from std.bit import count_leading_zeros
from std.math import frexp, inf, ldexp
from std.memory import bitcast
from ._exact_products import _Factor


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


def _normalized_factor(x: Float64) -> Tuple[UInt128, Int]:
    # Nonzero finite magnitude. Normalize subnormals too.
    var a = _Factor(x)
    var shift = Int(count_leading_zeros(a.mantissa)) - 11
    return UInt128(a.mantissa) << UInt128(shift), a.shift - 1074 - shift


def _mul_div_magnitude(a: Float64, b: Float64, c: Float64) -> Float64:
    # Round |a*b/c| once. Requires finite inputs and c != 0.
    if a == 0 or b == 0:
        return 0
    var u, eu = _normalized_factor(a)
    var v, ev = _normalized_factor(b)
    var d, ed = _normalized_factor(c)
    var p = u * v
    var scale = eu + ev - ed
    # 2^51 <= p/d < 2^54. Normalize to [2^52, 2^53).
    if p < d << 52:
        p <<= 1
        scale -= 1
    elif p >= d << 53:
        d <<= 1
        scale += 1
    if scale > 971:
        return inf[.float64]()
    if scale < -1127:
        return 0
    if scale < -1074:
        # Align to the subnormal grid before dividing. Each operand
        # still has at most 107 bits.
        d <<= UInt128(-1074 - scale)
        scale = -1074
    var q = p // d
    var twice = (p - q * d) << 1
    if twice > d or (twice == d and (q & 1)):
        q += 1
    return bitcast[.float64]((UInt64(scale + 1074) << 52) + UInt64(q))
