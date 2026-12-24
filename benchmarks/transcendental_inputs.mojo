"""Shared dyadic inputs for special function comparisons and timings."""

from std.math import abs, ldexp, nextafter
from std.memory import bitcast


def lambert_point(i: Int, group: Int) -> Tuple[Float64, Float64]:
    var j = (i * 421 + 13) % 1027
    var v = Float64(2 * j + 1) / 2048
    var t = ldexp(Float64(1), -Int32(2 + (i * 691) % 1021))
    var big = ldexp(1 + v / 2, Int32((i * 193) % 1024))
    var x = -v * Float64(23.0 / 64)
    var near = bitcast[.float64, 1](UInt64(0xBFD78B56362CEF38) - 1 - UInt64(j))
    if group == 0:
        return x, x
    if group == 1:
        return near, near
    if group == 2:
        var z = Float64(-0.36787944117144233) + ldexp(
            1 + v / 2, -Int32(5 + (i * 47) % 50)
        )
        return z, z
    if group == 3:
        return big, -t
    if group == 4:
        var bits = 1 + ((UInt64(j) * 4131278180793) & ((UInt64(1) << 52) - 1))
        var s = bitcast[.float64, 1](bits)
        return s if i % 2 else -s, -s
    if group == 5:
        var k = i % 4
        if k == 0:
            return 4 * v, x
        if k == 1:
            return big, -t
        if k == 2:
            return x, near
        return near, -0.125
    return 2 * v, -0.319 - v / 512


def integral_point(i: Int, group: Int) -> Tuple[Float64, Float64]:
    var j = (i * 333 + 37) % 1027
    var v = Float64(2 * j + 1) / 2048
    var t = ldexp(Float64(1), -Int32(1 + (i * 641) % 980))
    var r = Float64(2 * j + 1) / 32768
    if group == 0:
        return v, v
    if group == 1:
        return 1 + v * 39, 1 + v * 12
    if group == 2:
        return -v * 36, 1 + v * 250
    if group == 3:
        return t if i % 2 else -t, t
    if group == 4:
        return 684 + v * 32, 694 + v * 48
    if group == 5:
        var z = bitcast[.uint64, 1](Float64(0.3725074107813666))
        return bitcast[.float64, 1](z + UInt64(j) - 513), 1 - r
    var k = i % 5
    if k == 0:
        return v, t
    if k == 1:
        return -v, 100 + v * 200
    if k == 2:
        return 50 + v * 64, 1 + r
    if k == 3:
        return -8 * v, 1 - r
    return 39.5 + v, v


def zeta_point(i: Int, group: Int) -> Float64:
    var j = (i * 919 + 23) % 1027
    var v = Float64(2 * j + 1) / 2048
    var t = ldexp(Float64(1), -Int32(1 + (i * 641) % 980))
    var a = 1 + v * 16
    var b = Float64(-0.25) + v
    var offset = j + 1 if i % 2 else -j - 1
    var pole = bitcast[.float64, 1](UInt64(0x3FF0000000000000) + UInt64(offset))
    var neg = -0.25 - v * 258
    var even = Float64(-2 * (1 + j % 129))
    var u = bitcast[.uint64, 1](even)
    var zero = bitcast[.float64, 1](
        u + UInt64(1 + i % 7 if i % 2 else -1 - i % 7)
    )
    var k = group if group < 6 else i % 7
    if k == 0:
        return a
    if k == 1:
        return b
    if k == 2:
        return pole
    if k == 3:
        return neg
    if k == 4:
        return zero
    if group == 5:
        return 64 * v if i % 3 == 0 else t if i % 3 == 1 else -t
    return even if k == 5 else 65


def sine_point(i: Int, group: Int) -> Float64:
    var j = (i * 1009 + 11) % 1027
    var v = Float64(2 * j - 1027) / 4096
    var t = ldexp(Float64(1), -Int32(1 + (i * 641) % 1022))
    var a = Float64(1 + j)
    var b = nextafter(a, Float64(0) if i % 2 else a + 1)
    var half = 0.5 + ldexp(Float64(1), Int32((i * 11) % 52))
    var big = ldexp(1 + abs(v), Int32((i * 83) % 1024))
    var k = i % 6 if group == 6 else group
    if k == 0:
        return v
    if k == 1:
        return -b if i % 3 else b
    if k == 2:
        return half if i % 2 else -half
    if k == 3:
        return t if i % 2 else -t
    if k == 4:
        return big if i % 2 else -big
    return 64 * v
