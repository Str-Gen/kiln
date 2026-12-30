"""Enclosures using integer reduction. See docs/interval-elementary.md."""

from std.bit import count_leading_zeros
from std.builtin.globals import global_constant
from std.collections import Array
from std.math import abs, inf, nextafter
from std.memory import bitcast
from ._exact_products import _Factor
from .real_interval import RealInterval

# Fixed-point units of 2^-112. Keep room for input exponents.
comptime _ONE = Int128(1) << 112
comptime _LOG2 = Int128(0xB17217F7D1CF79ABC9E3B39803F2)
comptime _SMALL = Float64(1) / Float64(1 << 55)


def _product(a: Int128, b: Int128) -> Int128:
    # floor(ab/2^112) for nonnegative arguments below 2 units
    # of real magnitude. Fold the low carry into the cross term.
    comptime mask = Int128((1 << 56) - 1)
    var ah = a >> 56
    var al = a & mask
    var bh = b >> 56
    var bl = b & mask
    return ah * bh + ((ah * bl + al * bh + ((al * bl) >> 56)) >> 56)


def _directed[up: Bool](value: Int128, k: Int) -> Float64:
    # Round value * 2^(k-112) directly to the binary64 grid.
    # Magnitudes used here exclude Int128.min.
    if value == 0:
        return 0
    var negative = value < 0
    var ceil = up != negative
    var a = UInt128(-value if negative else value)
    var high = 127 - Int(count_leading_zeros(a))
    var exponent = high + k - 112
    var bits: UInt64
    if exponent > 1023:
        bits = UInt64(0x7FEFFFFFFFFFFFFF) + UInt64(ceil)
    elif exponent < -1074:
        bits = UInt64(ceil)
    else:
        # Keep 53 leading bits, fewer when the exponent is subnormal.
        var shift = max(high - 52, -962 - k)
        if shift > 0:
            var kept = a >> UInt128(shift)
            bits = UInt64(kept)
            if ceil and (kept << UInt128(shift)) != a:
                bits += 1
        else:
            bits = UInt64(a) << UInt64(-shift)
        # Add the biased exponent minus the implicit bit. A carry
        # can advance to the next binade or to positive infinity.
        bits += UInt64(max(0, exponent + 1022)) << 52
    var r = bitcast[.float64](bits)
    return -r if negative else r


def _bounds(y: Int128, error: Int128, k: Int = 0) -> RealInterval:
    return RealInterval(
        _directed[False](y - error, k), _directed[True](y + error, k)
    )


def _exp_point(x: Float64) -> RealInterval:
    var top = inf[.float64]()
    if x >= 1024:
        return RealInterval(Float64.max_finite, top)
    if x <= -1075:
        return RealInterval(0, bitcast[.float64](UInt64(1)))
    if x == 0:
        return RealInterval(1)
    if abs(x) < _SMALL:
        var one = Float64(1)
        if x < 0:
            return RealInterval(nextafter(one, Float64(0)), one)
        return RealInterval(one, nextafter(one, top))

    var f = _Factor(x)
    var a = Int128(f.mantissa) << Int128(f.shift - 962)
    if a < (Int128(1) << 63):
        # Around one, resolve second-order crossings with the exact
        # square and the two bounds 1+x+x²/2 and (2+x)/(2-x).
        var u = a if f.sign > 0 else -a
        var p = a * a
        var lo = _ONE + u + p // (2 * _ONE - min(u, Int128(0)))
        var d = 2 * _ONE - max(u, Int128(0))
        var hi = _ONE + u + (p + d - 1) // d
        return RealInterval(_directed[False](lo, 0), _directed[True](hi, 0))
    var k = (a + (_LOG2 >> 1)) // _LOG2
    var r = a - k * _LOG2
    if f.sign < 0:
        k = -k
        r = -r
    var t = _ONE
    var y = _ONE
    for j in range(1, 27):
        t = _product(t, abs(r)) // Int128(j)
        if t == 0:
            break
        y += -t if r < 0 and (j & 1) else t
    # At most 1551 units lost in reduction. The exponential's
    # derivative is below two here. Allow 128 for the series.
    return _bounds(y, 4096, Int(k))


def interval_exp(x: RealInterval) -> RealInterval:
    """Enclose exp on x. Empty maps to empty, unbounded limits to 0 or +inf.

    Accept any closed interval. Return a new value with no mutation or
    retained storage. Constant worst-case time and space for binary64.
    """
    if x.is_empty():
        return x
    var first = _exp_point(x.lower())
    if x.lower() == x.upper():
        return first
    return RealInterval(first.lower(), _exp_point(x.upper()).upper())


def _odd_reciprocals() -> Array[Int128, 26]:
    var a = Array[Int128, 26](fill=0)
    for i in range(26):
        a[i] = _ONE // Int128(2 * i + 1)
    return a^


def _fraction(n: Int128, d: Int128) -> Int128:
    # floor(n*Q/d) in two base-2^56 steps for 0 <= n < d < 2^55.
    var a = n << 56
    var b = a // d
    return (b << 56) + (((a - b * d) << 56) // d)


def _log_point(x: Float64) -> RealInterval:
    # Positive finite x. Normalize subnormals explicitly.
    var f = _Factor(x)
    var shift = Int(count_leading_zeros(f.mantissa)) - 11
    var n = Int128(f.mantissa) << Int128(shift)
    var k = Int128(f.shift - 1022 - shift)
    var d = Int128(1) << 52
    if n >= 3 * (d >> 1):
        d <<= 1
        k += 1
    # m=n/d is in [3/4,3/2), so |(m-1)/(m+1)| <= 1/5.
    var lo = k * _LOG2 + min(k, Int128(0))
    var hi = k * _LOG2 + max(k, Int128(0))
    if n != d:
        var t = _fraction(abs(n - d), n + d)
        var u = _product(t, t)
        comptime table = _odd_reciprocals()
        ref c = global_constant[table]()
        var y = c[25]
        for j in range(24, -1, -1):
            y = c[j] + _product(u, y)
        var v = 2 * _product(t, y)
        # All coefficients and nonnegative products were floored.
        if n > d:
            lo += v
            hi += v + 8
        else:
            lo -= v + 8
            hi -= v
    return RealInterval(_directed[False](lo, 0), _directed[True](hi, 0))


def interval_log(x: RealInterval) -> RealInterval:
    """Enclose natural log on the strictly positive part of x.

    Empty or nonpositive inputs yield empty. When positive arguments
    approach zero the lower limit is -inf. The upper limit is +inf for
    unbounded input above. No mutation or retained storage. Constant
    worst-case time and space for binary64.
    """
    if x.upper() <= 0:
        return RealInterval()
    var top = inf[.float64]()
    var low = -top
    if x.lower() > 0:
        var first = _log_point(x.lower())
        if x.lower() == x.upper():
            return first
        low = first.lower()
    if x.upper() == top:
        return RealInterval(low, top)
    return RealInterval(low, _log_point(x.upper()).upper())
