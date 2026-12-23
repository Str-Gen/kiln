"""Full signed-64-bit integer factors with unsigned results."""


def _magnitude(value: Int64) -> UInt64:
    # Negation in the unsigned domain also handles Int64.min.
    var bits = UInt64(value)
    return UInt64(0) - bits if value < 0 else bits


def _gcd_unsigned(a: UInt64, b: UInt64) -> UInt64:
    var x = a
    var y = b
    while y != 0:
        var remainder = x % y
        x = y
        y = remainder
    return x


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
