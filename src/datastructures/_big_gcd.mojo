"""Exact Euclidean steps batched by certified leading-word quotients."""
from std.bit import count_leading_zeros
from ._big_words import _trim, _compare_words
from ._big_division import _divide_words


def _top(x: List[UInt32], n: Int, shift: Int) -> Int64:
    # Top 62 bits aligned to the larger magnitude. Missing high words are zero.
    var high = UInt64(0)
    if n == len(x):
        high = UInt64(x[n - 1]) << 32
    high |= UInt64(x[n - 2])
    if shift <= 0:
        return Int64(high >> UInt64(-shift))
    return Int64(
        (high << UInt64(shift)) | (UInt64(x[n - 3]) >> UInt64(32 - shift))
    )


def _batch(mut x: List[UInt32], mut y: List[UInt32]) -> Bool:
    # x >= y > 0. Both leading windows have the same unit.
    var n = len(x)
    if len(y) < n - 1:
        return False
    var shift = Int(count_leading_zeros(x[n - 1])) - 2
    var high = _top(x, n, shift)
    var low = _top(y, n, shift)
    var a = Int64(1)
    var b = Int64(0)
    var c = Int64(0)
    var d = Int64(1)
    while low >= (Int64(1) << 31):
        var q = high // low
        var rem = high - q * low
        var u = a - q * c
        var v = b - q * d
        # The omitted fractions of x and y lie in [0,1).
        # Bound both the remainder and the previous divisor for
        # every possible tail before accepting this Euclidean step.
        var radius = abs(u) + abs(v)
        if (
            radius > Int64(Int32.max)
            or rem < radius
            or rem + radius >= low - abs(c) - abs(d)
        ):
            break
        a, b, c, d = c, d, u, v
        high, low = low, rem
    if b == 0:
        return False
    # The matrix row norms fit Int32.max. Each product sum
    # plus a signed base-2^32 carry fits in Int64. Both results
    # fit their old storage since the sequence decreases.
    var left = Int64(0)
    var right = Int64(0)
    for i in range(len(x)):
        var xi = Int64(x[i])
        var yi = Int64(y[i]) if i < len(y) else Int64(0)
        left += a * xi + b * yi
        right += c * xi + d * yi
        x[i] = UInt32(left)
        if i < len(y):
            y[i] = UInt32(right)
        left >>= 32
        right >>= 32
    _trim(x)
    _trim(y)
    return True


def _small(x: List[UInt32]) -> UInt64:
    var word = UInt64(0)
    if x:
        word = UInt64(x[0])
        if len(x) == 2:
            word |= UInt64(x[1]) << 32
    return word


def _gcd_words(a: List[UInt32], b: List[UInt32]) -> List[UInt32]:
    """Greatest common divisor of trimmed magnitudes, zero for two zeros."""
    # Work on copies. After a successful batch, x >= y.
    var x = a.copy()
    var y = b.copy()
    if _compare_words(x, y) < 0:
        x, y = y^, x^
    while y and len(x) > 2:
        if not _batch(x, y):
            var _, r = _divide_words(x, y)
            x = y^
            y = r^
    if not y:
        return x^
    var high = _small(x)
    var low = _small(y)
    while low:
        high, low = low, high % low
    var result: List[UInt32] = [UInt32(high), UInt32(high >> 32)]
    _trim(result)
    return result^
