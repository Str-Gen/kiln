"""Exact dyadic inputs for tail, inverse and integral measurements."""

from std.math import ldexp


def probability(i: Int, mode: Int) -> Float64:
    if mode == 2 or mode == 4:
        return ldexp(Float64(1), -Int32(1 + (i * 193) % 1020))
    if mode == 5:
        return 0.5
    return Float64(2 * ((i * 61 + 23) % 2048) + 1) / 4096


def gamma_point(i: Int, mode: Int) -> Tuple[Float64, Float64]:
    var j = (53 * i + 7) % 1024
    var u = Float64(2 * j + 1)
    var v = Float64(2 * ((109 * i + 13) % 1024) + 1)
    if mode == 0:
        return u / 64, v / 32
    if mode == 1:
        return Float64(33 + j) / 1024, ldexp(
            Float64(1), -Int32(1 + (i * 173) % 1020)
        )
    if mode == 2:
        return 1 + u / 32, 640 + v / 8
    if mode == 3:
        var a = 384 + u / 4
        return a, a * Float64(256 + j % 1536) / 1024
    if mode == 4:
        var scale = ldexp(Float64(1), Int32(6 + i % 10))
        var a = scale * scale
        return a, a + (v - 1024) * scale / 32
    if mode == 5:
        return ldexp(Float64(1), -Int32(51 + (i * 193) % 950)), v / 512
    var m = i % 5
    if m == 0:
        return u / 64, v / 32
    if m == 1:
        return 0.25, v / 2048
    if m == 2:
        return 1, v / 8
    if m == 3:
        return 1024, 960 + v / 16
    return 32, 30 + v / 256


def beta_point(i: Int, mode: Int) -> Tuple[Float64, Float64, Float64]:
    var k = (i * 17 + 3) % 1024
    var u = Float64(2 * ((53 * i + 7) % 1024) + 1)
    var v = Float64(2 * ((109 * i + 13) % 1024) + 1)
    var x = Float64(2 * k + 1) / 2048
    if mode == 0:
        return 1 + u / 32, 1 + v / 32, x
    if mode == 1:
        return (u + 64) / 2048, (v + 64) / 2048, x
    if mode == 2:
        return (
            8 + u / 8,
            8 + v / 8,
            ldexp(Float64(1), -Int32(1 + (193 * i) % 127)),
        )
    if mode == 3:
        return (u + 64) / 512, 32 + v / 8, x / 32
    if mode == 4:
        var scale = ldexp(Float64(1), Int32(6 + i % 10))
        var a = scale * scale
        return a, a, 0.5 + (x - 0.5) * 16 / scale
    if mode == 5:
        return ldexp(Float64(1), -Int32(51 + (i * 193) % 950)), 1 + v / 256, x
    if i % 4 == 0:
        return u / 32, v / 32, x
    if i % 4 == 1:
        return 0.5, 0.5, x
    if i % 4 == 2:
        return 1e6, 1e6, 0.5 + (x - 0.5) / 256
    return 1024, 256, 0.75 + x / 8


def error_point(i: Int, mode: Int) -> Tuple[Float64, Float64]:
    var x = Float64(2 * ((i * 61 + 23) % 2048) + 1) / 4096
    var u = ldexp(Float64(1), -Int32(1 + i % 52))
    var v = ldexp(Float64(1), -Int32(1 + (193 * i) % 1022))
    if mode == 0:
        return x - 0.5, x + 0.5
    if mode == 1:
        return 2 * x - 1, 2 * x
    if mode == 2:
        return v, v
    if mode == 3:
        return 1 - u, 2 - u
    if mode == 4:
        return -1 + u, 1 + u
    if i % 2:
        return -v, v
    return x - 0.5, x + 0.5


def owen_point(i: Int, mode: Int) -> Tuple[Float64, Float64]:
    var x = Float64(2 * ((i * 61 + 23) % 2048) + 1) / 4096
    var u = Float64(2 * ((i * 37 + 19) % 1024) + 1) / 2048
    if mode == 0:
        return x, u
    if mode == 1:
        return 12 * x, 2 * u - 1
    if mode == 2:
        return 16 * x - 8, 1 + u * 7
    if mode == 3:
        return 27 + 10 * x, u
    if mode == 4:
        return x * 5, ldexp(Float64(1), -Int32(1 + (193 * i) % 989))
    if mode == 5:
        return x - 0.5, ldexp(Float64(1), Int32(1 + (193 * i) % 104))
    if i % 4 == 0:
        return 0, x
    if i % 4 == 1:
        return u, 1
    if i % 4 == 2:
        return 34 * x, 2 * u - 1
    return 3 * x, 1 + u
