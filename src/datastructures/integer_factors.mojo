"""Full signed-64-bit integer factors with unsigned results."""

from std.bit import count_trailing_zeros


def _magnitude(value: Int64) -> UInt64:
    # Negation in the unsigned domain also handles Int64.min.
    var bits = UInt64(value)
    return UInt64(0) - bits if value < 0 else bits


def _gcd_unsigned(a: UInt64, b: UInt64) -> UInt64:
    if a == 0 or b == 0:
        return a | b
    # Strip common powers of two once. For two odd values the
    # difference is even and has the same gcd with the smaller one.
    var shift = count_trailing_zeros(a | b)
    var x = a >> count_trailing_zeros(a)
    var y = b >> count_trailing_zeros(b)
    while x != y:
        # Trailing zero count is independent of the subtraction
        # direction, so the shift can be computed before ordering.
        var difference = x - y
        var remove = count_trailing_zeros(difference)
        var magnitude = difference if x > y else UInt64(0) - difference
        x = min(x, y)
        y = magnitude >> remove
    return x << shift


def gcd_magnitude(a: Int64, b: Int64) -> UInt64:
    """Return the nonnegative gcd, including gcd(0,0)=0.

    Handles every signed-64-bit pair. No allocation or mutation. Uses
    O(log(max(|a|,|b|)+1)) word operations and O(1) space.
    """
    return _gcd_unsigned(_magnitude(a), _magnitude(b))


def checked_lcm(a: Int64, b: Int64) raises -> UInt64:
    """Return the nonnegative lcm, or raise on unsigned-64-bit overflow.

    Either zero input gives zero. Inputs are unchanged. Same bounds as gcd.
    """
    var x = _magnitude(a)
    var y = _magnitude(b)
    if x == 0 or y == 0:
        return 0
    var reduced = x // _gcd_unsigned(x, y)
    if reduced > UInt64.max // y:
        raise Error("least common multiple exceeds UInt64.max")
    return reduced * y


comptime _Coefficient = SIMD[DType.int128, 1]


@fieldwise_init
struct BezoutCertificate(ImplicitlyCopyable):
    """Integer combination a*x+b*y=gcd for two signed-64-bit inputs."""

    var gcd: UInt64
    var x: _Coefficient
    var y: _Coefficient


def extended_gcd(a: Int64, b: Int64) -> BezoutCertificate:
    """Certify gcd of any signed-64-bit pair using signed-128 coefficients.

    For two zeros return (0,1,0). O(log(max(|a|,|b|)+1)) word operations,
    O(1) space. No allocation, input mutation or failure.
    """
    var r = _magnitude(a)
    var next_r = _magnitude(b)
    var x = _Coefficient(1)
    var next_x = _Coefficient(0)
    var y = _Coefficient(0)
    var next_y = _Coefficient(1)
    while next_r != 0:
        var quotient = r // next_r
        var remainder = r % next_r
        var new_x = x - _Coefficient(quotient) * next_x
        var new_y = y - _Coefficient(quotient) * next_y
        r = next_r
        next_r = remainder
        x = next_x
        next_x = new_x
        y = next_y
        next_y = new_y
    return BezoutCertificate(r, -x if a < 0 else x, -y if b < 0 else y)


def modular_exponentiation(
    base: Int64, exponent: UInt64, modulus: UInt64
) raises -> UInt64:
    """Return base**exponent modulo modulus in [0, modulus). See CLRS 31.6.

    Reduce a negative base to its nonnegative residue. An exponent of zero
    gives one, or zero for modulus one. Reject modulus zero. Repeated
    squaring with 128-bit products takes O(log(exponent+1)) word operations
    and O(1) space for every 64-bit input. Timing depends on the exponent,
    so do not use it with secret values.
    """
    if modulus == 0:
        raise Error("modular exponentiation requires a nonzero modulus")
    var factor = _magnitude(base) % modulus
    if base < 0 and factor:
        factor = modulus - factor
    var result = UInt64(1) % modulus
    var remaining = exponent
    while remaining:
        if remaining & 1:
            result = UInt64(
                UInt128(result) * UInt128(factor) % UInt128(modulus)
            )
        remaining >>= 1
        if remaining:
            factor = UInt64(
                UInt128(factor) * UInt128(factor) % UInt128(modulus)
            )
    return result
