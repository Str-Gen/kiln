"""Shared exact binary64 inputs for the gamma family."""

from std.math import ldexp


def gamma_point(i: Int, mode: Int) -> Float64:
    var v = Float64(2 * ((i * 109 + 11) % 4096) + 1) / 64
    var near = Float64(1 if i % 2 else -1) / 1073741824
    var k = Float64((13 * i + 9) % 251 + 1)
    if mode == 0:
        return v
    if mode == 1:
        return -v
    if mode == 2:
        return near - k
    if mode == 3:
        return 0.5 - k
    if mode == 4:
        return ldexp(1 + Float64(i % 16) / 16, Int32(1 + i % 61))
    if mode == 5:
        return 0.5 - k + near / 1024
    return 32 + v


def gamma_pair(i: Int, mode: Int) -> Tuple[Float64, Float64]:
    var a = Float64(i + 1) / 32
    var b = Float64((i * 19 + 3) % 1536 + 1) / 32
    var d = Float64(-1 if i % 2 else 1) * Float64((i * 3) % 8 + 1) / 8
    var base = 1 + Float64(i % 16) / 16
    if mode == 0:
        return a, b - a
    if mode == 1:
        return ldexp(base, Int32(4 + i % 49)), d * 4
    if mode == 2:
        return ldexp(base, Int32(60 + i % 931)), d
    return ldexp(base, Int32(-20 - i % 960)), Float64(1.25)
