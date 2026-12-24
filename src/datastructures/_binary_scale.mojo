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
